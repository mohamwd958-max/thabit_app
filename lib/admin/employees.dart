import 'route_page.dart';
import 'add_session.dart';
import 'session_log_history_page.dart';
import 'timeline_page.dart';
import 'session_notes_page.dart';
import 'anchor_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';
import 'waves.dart';
import 'profile.dart';
import 'device_page.dart';
import 'view_page.dart';

String _norm(String x) => x.toLowerCase().replaceAll(RegExp(r'[^a-z0-9؀-ۿ]'), '');

String? _col(Map r, String k) {
  final n = _norm(k);
  for (final c in r.keys) {
    if (c == k) return c as String;
  }
  for (final c in r.keys) {
    if (_norm('$c') == n) return c as String;
  }
  if (k == 'status_as_of_today') {
    for (final c in r.keys) {
      if (RegExp('status', caseSensitive: false).hasMatch('$c')) return c as String;
    }
  }
  return null;
}

dynamic _val(Map r, String k) {
  final c = _col(r, k);
  return c == null ? null : r[c];
}

/// Same grouping rules as the website: [group key, raw status text].
(String, String) _stat(Map r) {
  final raw = ss(_val(r, 'status_as_of_today')).trim(), s = raw.toLowerCase();
  if (s.isEmpty) return ('active', '');
  if (RegExp(r'terminat|منته|ملغ|مفصول').hasMatch(s)) return ('terminated', raw);
  if (RegExp(r'paus|موقوف|متوقف|ايقاف|إيقاف|وقف').hasMatch(s)) return ('paused', raw);
  if (RegExp(r'past|سابق|قديم').hasMatch(s)) return ('past', raw);
  if (RegExp(r'pend|انتظار|منتظر|معلق').hasMatch(s)) return ('pending', raw);
  if (RegExp(r'^(active|نشط|شغال|شغّال|فعال|مفعل)').hasMatch(s)) return ('active', raw);
  return ('x:${s.replaceAll(RegExp(r'\s+'), ' ')}', raw);
}

String _type(dynamic v) {
  final s = ss(v).toLowerCase();
  return RegExp(r'^full|كامل').hasMatch(s) ? 'full' : (RegExp(r'^part|جزئ').hasMatch(s) ? 'part' : '');
}

const _base = [('active', 'Active · شغّالين'), ('pending', 'Pending · منتظرين'), ('paused', 'Paused · موقوفين'), ('past', 'Past · سابقين'), ('terminated', 'Terminated · منتهي')];

/// Dashboard > Employees > Trainees: every student grouped by status, search, tap to open the quick card.
class EmployeesTab extends StatefulWidget {
  const EmployeesTab({super.key});
  @override
  State<EmployeesTab> createState() => _EmployeesTabState();
}

class _EmployeesTabState extends State<EmployeesTab> {
  List<Map<String, dynamic>>? _rows;
  Map<String, Map<String, dynamic>> _logins = {};
  final Set<String> _showPw = {};
  String _q = '', _open = '', _msg = '', _err = '';
  bool _busy = false;
  int _sub = 0;
  List<Map<String, dynamic>> _waves = [];
  bool _newOpen = false;
  Map<String, String>? _cred;
  Map<String, String>? _pend;
  final _nName = TextEditingController(), _nUser = TextEditingController(), _lu = TextEditingController();
  String _nWave = '';
  bool _showNew = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Adm.get('basic_info?select=*&order=trainee.asc');
      final rows = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _err = '';
      });
      Adm.get('waves?select=id,name&order=id.asc').then((d) {
        if (d is List && mounted) setState(() => _waves = d.map((e) => Map<String, dynamic>.from(e as Map)).toList());
      }).catchError((_) {});
      _reloadLogins();
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  Future<void> _reloadLogins() async {
    try {
      final d = await Adm.rpc('admin_list_trainee_logins');
      if (d is List && mounted) setState(() => _logins = {for (final x in d) '${(x as Map)['out_trainee_id']}': Map<String, dynamic>.from(x)});
    } catch (_) {}
  }

  String _waveName(Map r) {
    final id = r['wave_id'];
    if (id == null) return 'بدون Batch';
    final w = _waves.where((e) => '${e['id']}' == '$id');
    return w.isEmpty ? 'Batch $id' : ss(w.first['name']);
  }

  bool _isNew(Map r) {
    final c = DateTime.tryParse(ss(r['created_at']));
    return (!_logins.containsKey('${r['id']}') && _logins.isNotEmpty) || (c != null && DateTime.now().difference(c).inDays < 7);
  }

  String _loginErr(Object x) {
    final m = '$x';
    return m.contains('username_taken') ? 'اسم المستخدم ده موجود، جرّب غيره' : (m.contains('bad_username') ? 'اسم المستخدم لازم حروف إنجليزي وأرقام (. _ -) بس' : '❌ $m');
  }

  Future<void> _mkLogin(Map<String, dynamic> r) async {
    final u = _lu.text.trim();
    if (u.isEmpty) {
      setState(() => _msg = 'اكتب اسم المستخدم');
      return;
    }
    try {
      await Adm.rpc('admin_create_trainee_login', {'p_trainee_id': '${r['id']}', 'p_username': u});
      await _reloadLogins();
      _showPw.add('${r['id']}');
      _lu.clear();
      _msg = 'اتعمل الحساب ✓';
    } catch (e) {
      _msg = _loginErr(e);
    }
    if (mounted) setState(() {});
  }

  Future<void> _resetPw(Map<String, dynamic> r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        title: const Text('هيتعمل باسورد جديد وده القديم هيبطل يشتغل، وهيتخرّج الطالب من أي جلسة مفتوحة. تكمل؟', style: TextStyle(color: Th.cream, fontSize: 15)),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('كمّل'))],
      ),
    );
    if (ok != true) return;
    try {
      await Adm.rpc('admin_reset_trainee_password', {'p_trainee_id': '${r['id']}'});
      await _reloadLogins();
      _showPw.add('${r['id']}');
      _msg = 'اتعمل باسورد جديد ✓';
    } catch (e) {
      _msg = '❌ $e';
    }
    if (mounted) setState(() {});
  }

  String _today() => DateTime.now().toIso8601String().substring(0, 10);

  Future<void> _create() async {
    if (_busy) return;
    final user = _nUser.text.trim();
    var name = _nName.text.trim();
    if (user.isEmpty) {
      setState(() => _msg = 'اكتب اسم المستخدم');
      return;
    }
    setState(() {
      _busy = true;
      _msg = '';
    });
    try {
      var p = _pend;
      if (p == null) {
        if (name.isEmpty) {
          setState(() {
            _busy = false;
            _msg = 'اكتب الاسم';
          });
          return;
        }
        final rows = await Adm.postRet('basic_info', {'trainee': name, 'status_as_of_today': 'Active', 'joining_date': _today(), 'wave_id': _nWave.isEmpty ? null : int.parse(_nWave)});
        p = {'id': '${rows[0]['id']}', 'name': name};
        if (_nWave.isNotEmpty) waveLog(int.parse(_nWave), 'create', {'id': rows[0]['id'], 'trainee': name}, 'متدرب جديد', null, null);
      }
      p['user'] = user;
      _pend = p;
      final r = await Adm.rpc('admin_create_trainee_login', {'p_trainee_id': p['id'], 'p_username': user});
      _cred = {'name': p['name']!, 'username': ss(r['username']), 'password': ss(r['password'])};
      _pend = null;
      _newOpen = false;
      _nName.clear();
      _nUser.clear();
      await _load();
    } catch (e) {
      _msg = _pend != null ? '${_loginErr(e)}' : '❌ $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  String _name(Map r) => ss(_val(r, 'trainee')).isEmpty ? (ss(_val(r, 'name')).isEmpty ? '?' : ss(_val(r, 'name'))) : ss(_val(r, 'trainee'));

  Future<void> _setType(Map<String, dynamic> r, String v) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _msg = 'Saving…';
    });
    try {
      await Adm.patch('basic_info?id=eq.${Uri.encodeComponent('${r['id']}')}', {'attendance_type': v});
      r['attendance_type'] = v;
      _msg = 'Saved ✓';
    } catch (e) {
      _msg = '❌ $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  void _soon() => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الشاشة دي بتتنقل في الخطوة الجاية.')));

  Widget _seg(Map<String, dynamic> r) {
    final t = _type(r['attendance_type']);
    Widget b(String label, String key, String v) => Expanded(
          child: GestureDetector(
            onTap: () => _setType(r, v),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: t == key ? Th.cream : Colors.transparent, borderRadius: BorderRadius.circular(12)),
              child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: t == key ? Th.onInk : Th.cream)),
            ),
          ),
        );
    return Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: kGbd)), child: Row(children: [b('Full-timer', 'full', 'Full-timer'), b('Part-timer', 'part', 'Part-timer')]));
  }

  Widget _loginBox(Map<String, dynamic> r) {
    final id = '${r['id']}', l = _logins[id];
    Widget wrap(List<Widget> c) => Container(margin: const EdgeInsets.only(top: 10), padding: const EdgeInsets.all(10), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kGbd)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('بيانات الدخول', style: TextStyle(fontWeight: FontWeight.w800, color: Th.cream)), ...c]));
    if (l == null) {
      return wrap([
        const Hint('لسه ما اتعملش حساب للمتدرب ده.'),
        TextField(controller: _lu, textDirection: TextDirection.ltr, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'username (من غير @thabit.com)')),
        const SizedBox(height: 8),
        TextButton(onPressed: () => _mkLogin(r), child: const Text('اعمل الحساب')),
      ]);
    }
    final pw = ss(l['out_password']), sh = _showPw.contains(id);
    return wrap([
      const SizedBox(height: 6),
      Text('اسم المستخدم: ${l['out_username']}', textDirection: TextDirection.ltr, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700)),
      if (pw.isNotEmpty) ...[
        Row(children: [
          Expanded(child: Text('الباسورد: ${sh ? pw : '••••••••••'}', textDirection: TextDirection.ltr, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700))),
          TextButton(onPressed: () => setState(() => sh ? _showPw.remove(id) : _showPw.add(id)), child: Text(sh ? 'إخفاء' : 'إظهار')),
        ]),
        TextButton(
          onPressed: () async {
            final m = 'أهلاً ${_name(r)}،\nده حسابك على منصة ثابت:\nالرابط: https://mohamwd958-max.github.io/portal.github.io/\nاسم المستخدم: ${l['out_username']}\nالباسورد: $pw\nمن فضلك ما تشاركش الباسورد مع أي حد.';
            await Clipboard.setData(ClipboardData(text: m));
            if (mounted) setState(() => _msg = 'اتنسخت ✓');
          },
          child: const Text('انسخ رسالة جاهزة للإرسال'),
        ),
        TextButton(onPressed: () => _resetPw(r), child: const Text('🔄 Regenerate')),
      ] else ...[
        const Hint('الباسورد القديم مش محفوظ بشكل مقروء (الحسابات القديمة بتخزّن نسخة مشفّرة بس). تقدر تعمل باسورد جديد وتبعته.'),
        TextButton(onPressed: () => _resetPw(r), child: const Text('إنشاء باسورد جديد وإظهاره')),
      ],
    ]);
  }

  Widget _row(Map<String, dynamic> r) {
    final id = '${r['id']}', open = _open == id, nm = _name(r), t = _type(r['attendance_type']);
    final dot = t == 'full' ? const Color(0xFF22C55E) : (t == 'part' ? const Color(0xFFF97316) : kGbd);
    Widget act(String l) => GestureDetector(onTap: l == 'Profile' ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(row: r))) : (l == 'الجهاز' ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => DevicePage(row: r))) : (l == 'Timeline' ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => TimelinePage(tid: ss(r['id']), name: ss(r['trainee'])))) : (l == 'View page' ? () => _viewPage(r) : (l == 'خط السير' ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoutePage(tid: ss(r['id']), name: ss(r['trainee'])))) : (l == 'أضيف جلسة' ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddSessionPage(tid: ss(r['id']), name: ss(r['trainee'])))) : (l == 'سجل الجلسات' ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => SessionLogHistoryPage(tid: ss(r['id']), name: ss(r['trainee'])))) : (l == 'نوتس' ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => SessionNotesPage(tid: ss(r['id']), name: ss(r['trainee'])))) : (l == 'Anchor' ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => AnchorPage(tid: ss(r['id']), name: ss(r['trainee'])))) : (l == 'المنهج' ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(row: r, initialTab: 'cur'))) : _soon))))))))), child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kGbd)), child: Text(l, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700, fontSize: 13))));
    return Column(children: [
      GestureDetector(
        onTap: () => setState(() {
          _open = open ? '' : id;
          _msg = '';
        }),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd)),
          child: Row(children: [
            CircleAvatar(radius: 17, backgroundColor: const Color(0x1FFFFFFF), child: Text(nm.trim().isEmpty ? '?' : nm.trim()[0].toUpperCase(), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800))),
            const SizedBox(width: 12),
            Expanded(child: Text(r['global_no'] == null ? nm : '$nm  ·  #${r['global_no']}${r['wave_no'] != null ? ' (B${r['wave_id']}-${r['wave_no']})' : ''}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: Th.cream))),
            if (_isNew(r)) Container(margin: const EdgeInsetsDirectional.only(end: 6), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: const Color(0xFF16A34A), borderRadius: BorderRadius.circular(99)), child: Text('NEW${_logins.containsKey(id) ? '' : ' · بدون حساب'}', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800))),
            Container(margin: const EdgeInsetsDirectional.only(end: 8), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: kGbd)), child: Text(_waveName(r), style: const TextStyle(color: kInk2, fontSize: 10.5))),
            Container(width: 10, height: 10, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
          ]),
        ),
      ),
      if (open)
        ACard(children: [
          _seg(r),
          _loginBox(r),
          if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_msg, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700, fontSize: 13))),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [act('Profile'), act('الجهاز'), act('Timeline'), act('المنهج'), act('الوسائط'), act('View page'), act('خط السير'), act('أضيف جلسة'), act('سجل الجلسات'), act('نوتس'), act('Anchor')]),
        ]),
    ]);
  }

  /// Same as the website's "View page": a temporary read-only token opens the student's own page in the browser.
  Future<void> _viewPage(Map r) async {
    try {
      final t = await Adm.rpc('admin_view_token', {'p_trainee': ss(r['id'])});
      final base = kMockBase.replaceFirst('mock.html', 'home.html');
      final u = '$base#vt=${Uri.encodeComponent(ss(t))}&vn=${Uri.encodeComponent(ss(r['trainee']))}&vi=${Uri.encodeComponent(ss(r['id']))}';
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => ViewPage(url: u, name: ss(r['trainee']), tid: ss(r['id']))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final q = _q.trim().toLowerCase();
    final groups = <(String, String)>[..._base];
    final custom = <String, String>{};
    if (rows != null) {
      for (final r in rows) {
        final s = _stat(r);
        if (s.$1.startsWith('x:') && !custom.containsKey(s.$1)) custom[s.$1] = s.$2;
      }
    }
    groups.addAll((custom.entries.toList()..sort((a, b) => a.value.compareTo(b.value))).map((e) => (e.key, e.value)));
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 30), children: [
        Row(children: [Pill('Trainees', _sub == 0, () => setState(() => _sub = 0)), const SizedBox(width: 10), Pill('Trainers', _sub == 1, () => setState(() => _sub = 1))]),
        const SizedBox(height: 12),
        if (_sub == 1) const Hint('قسم المدرّبين لسه تحت التجهيز.'),
        if (_sub == 0) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: GestureDetector(
              onTap: () => setState(() {
                _newOpen = !_newOpen;
                _cred = null;
                _pend = null;
                _msg = '';
              }),
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), decoration: BoxDecoration(color: kAc, borderRadius: BorderRadius.circular(13)), child: const Text('+ متدرب جديد', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF04231A)))),
            ),
          ),
          const SizedBox(height: 10),
          if (_cred != null)
            ACard(title: 'اتعمل الحساب ✓', children: [
              KV('الاسم', _cred!['name']!),
              KV('اسم المستخدم', _cred!['username']!),
              KV('الباسورد', _showNew ? _cred!['password']! : '••••••••••'),
              Row(children: [
                TextButton(onPressed: () => setState(() => _showNew = !_showNew), child: Text(_showNew ? 'إخفاء' : 'إظهار')),
                TextButton(
                  onPressed: () async {
                    final c = _cred!;
                    await Clipboard.setData(ClipboardData(text: 'أهلاً ${c['name']}،\nده حسابك على منصة ثابت:\nالرابط: https://mohamwd958-max.github.io/portal.github.io/\nاسم المستخدم: ${c['username']}\nالباسورد: ${c['password']}\nمن فضلك ما تشاركش الباسورد مع أي حد.'));
                    if (mounted) setState(() => _msg = 'اتنسخت ✓');
                  },
                  child: const Text('انسخ رسالة جاهزة للإرسال'),
                ),
                TextButton(onPressed: () => setState(() => _cred = null), child: const Text('تم')),
              ]),
              const Hint('الباسورد بيظهر هنا بس. ابعته للمتدرب برسالة خاصة (مش في جروب)، وهو يقدر يغيّره بعد أول دخول.'),
            ]),
          if (_newOpen && _cred == null)
            ACard(title: 'متدرب جديد', children: [
              if (_pend == null) TextField(controller: _nName, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'الاسم')) else Hint('البروفايل اتعمل لـ ${_pend!['name']} لكن الحساب لسه.'),
              const SizedBox(height: 8),
              TextField(controller: _nUser, textDirection: TextDirection.ltr, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'اسم المستخدم (بدون @thabit.com)  ahmed.ali')),
              if (_pend == null)
                DropdownButtonFormField<String>(
                  value: _nWave.isEmpty ? '' : _nWave,
                  dropdownColor: const Color(0xFF1A1A1E),
                  style: const TextStyle(color: Th.cream),
                  items: [const DropdownMenuItem(value: '', child: Text('بدون Batch')), for (final w in _waves) DropdownMenuItem(value: '${w['id']}', child: Text(ss(w['name'])))],
                  onChanged: (v) => setState(() => _nWave = v ?? ''),
                ),
              if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg, style: const TextStyle(color: Color(0xFFFF8A8A)))),
              const SizedBox(height: 8),
              Row(children: [TextButton(onPressed: _busy ? null : _create, child: Text(_pend != null ? 'اعمل الحساب' : 'إنشاء الحساب')), TextButton(onPressed: () => setState(() {
                    _newOpen = false;
                    _pend = null;
                    _msg = '';
                  }), child: const Text('إلغاء'))]),
              const Hint('تاريخ الانضمام = النهارده. تقدر تعدّله بعدين.'),
            ]),
          TextField(
            onChanged: (v) => setState(() => _q = v),
            style: const TextStyle(color: Th.cream),
            decoration: InputDecoration(hintText: 'Search for a trainee…', hintStyle: const TextStyle(color: kInk2), filled: true, fillColor: const Color(0x14FFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kGbd))),
          ),
          const SizedBox(height: 10),
          if (_err.isNotEmpty) Text('❌ $_err', style: const TextStyle(color: Color(0xFFFF8A8A))),
          if (rows == null && _err.isEmpty) const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator(color: Th.cream))),
          if (rows != null)
            for (final g in groups)
              ...(() {
                final list = rows.where((r) => _stat(r).$1 == g.$1 && (q.isEmpty || _name(r).toLowerCase().contains(q))).toList();
                if (list.isEmpty) return <Widget>[];
                return <Widget>[
                  Padding(padding: const EdgeInsets.fromLTRB(2, 14, 2, 4), child: Text('${g.$2} (${list.length})', style: const TextStyle(color: kInk2, fontWeight: FontWeight.w800, fontSize: 13))),
                  for (final r in list) g.$1 == 'active' ? _row(r) : Opacity(opacity: 0.55, child: _row(r)),
                ];
              })(),
        ],
      ]),
    );
  }
}
