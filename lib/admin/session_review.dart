import 'dart:async';
import 'dart:convert';
import 'route_editor.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

String hms(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';
String t5(dynamic v) => ss(v).length >= 5 ? ss(v).substring(0, 5) : ss(v);

int minsBetween(String a, String b) {
  int? p(String v) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(v);
    return m == null ? null : int.parse(m[1]!) * 60 + int.parse(m[2]!);
  }

  final x = p(a), y = p(b);
  return (x == null || y == null || y <= x) ? 0 : y - x;
}

class SessionOps {
  /// Punch out: closes the running session as "pending review" and banks the minutes right away.
  /// Seconds the session was paused (including a pause that is still on).
  static int pausedSecs(Map r) {
    var p = nn(r['paused_s']).toInt();
    final a = DateTime.tryParse(ss(r['paused_at']));
    if (a != null) p += DateTime.now().difference(a.toLocal()).inSeconds.clamp(0, 99999999);
    return p;
  }

  /// Starts a running session (only ever after you said yes).
  static Future<void> punchIn(String sid) async {
    final now = DateTime.now();
    final day = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final a = await Adm.get('daily_supply?select=session_number&trainee_id=eq.$sid&order=session_number.desc.nullslast&limit=1') as List;
    final b = await Adm.get('session_live?select=session_number&trainee_id=eq.$sid&order=session_number.desc.nullslast&limit=1') as List;
    final n = [if (a.isNotEmpty) nn(a.first['session_number']), if (b.isNotEmpty) nn(b.first['session_number'])].fold<num>(0, (x, y) => x > y ? x : y).toInt() + 1;
    await Adm.post('session_live', {'trainee_id': sid, 'day': day, 'session_number': n, 'start_time': hms(now), 'status': 'running'});
  }

  static Future<void> pause(Map<String, dynamic> r) async {
    await Adm.patch('session_live?id=eq.${r['id']}', {'paused_at': DateTime.now().toUtc().toIso8601String()});
  }

  static Future<void> resume(Map<String, dynamic> r) async {
    await Adm.patch('session_live?id=eq.${r['id']}', {'paused_s': pausedSecs(r), 'paused_at': null});
  }

  static Future<void> punchOut(Map<String, dynamic> r) async {
    final en = hms(DateTime.now().subtract(Duration(seconds: pausedSecs(r)))); // paused minutes are not counted
    await Adm.patch('session_live?id=eq.${r['id']}', {'end_time': en, 'status': 'pending', 'ask_at': null, 'paused_at': null, 'updated_at': DateTime.now().toUtc().toIso8601String()});
    try {
      final mn = minsBetween(t5(r['start_time']), t5(en));
      if (mn > 0) {
        final ex = await Adm.get('daily_supply?select=id&trainee_id=eq.${r['trainee_id']}&supply_date=eq.${r['day']}&limit=1');
        final bd = {'session_number': r['session_number'], 'start_time': t5(r['start_time']), 'end_time': t5(en), 'total_minutes': mn, 'parts_count': 1, 'session_type': 'mono'};
        if (ex is List && ex.isNotEmpty) {
          await Adm.patch('daily_supply?id=eq.${ex[0]['id']}', bd);
        } else {
          await Adm.post('daily_supply', {'trainee_id': r['trainee_id'], 'supply_date': r['day'], ...bd});
        }
      }
    } catch (_) {}
  }

  /// Fixes the start / end of a finished session (live row + the banked daily_supply minutes).
  static Future<void> setTimes(Map<String, dynamic> r, String st, String en) async {
    final mn = minsBetween(st, en);
    if (mn <= 0) throw Exception('النهاية لازم تكون بعد البداية');
    await Adm.patch('session_live?id=eq.${r['id']}', {'start_time': '$st:00', 'end_time': '$en:00', 'updated_at': DateTime.now().toUtc().toIso8601String()});
    final ex = await Adm.get('daily_supply?select=id&trainee_id=eq.${r['trainee_id']}&supply_date=eq.${r['day']}&limit=1');
    final bd = {'start_time': st, 'end_time': en, 'total_minutes': mn};
    if (ex is List && ex.isNotEmpty) {
      await Adm.patch('daily_supply?id=eq.${ex[0]['id']}', bd);
    } else {
      await Adm.post('daily_supply', {'trainee_id': r['trainee_id'], 'supply_date': r['day'], 'session_number': r['session_number'], 'parts_count': 1, 'session_type': 'mono', ...bd});
    }
  }

  static Future<void> extend(Map<String, dynamic> r) =>
      Adm.patch('session_live?id=eq.${r['id']}', {'ask_at': null, 'ask_after_min': (nn(r['ask_after_min']) == 0 ? 60 : nn(r['ask_after_min'])) + 60, 'updated_at': DateTime.now().toUtc().toIso8601String()});

  static Future<void> drop(dynamic id) => Adm.patch('session_live?id=eq.$id', {'status': 'dropped', 'updated_at': DateTime.now().toUtc().toIso8601String()});
}

class _Rv {
  bool on = true;
  String source = 'free', subject = '', content = '';
  String? ref;
  final TextEditingController sc = TextEditingController(), cc = TextEditingController();
}

/// Session review (approve a finished session): number, time, titles, metrics, log cells, flags and the "revise what?" list.
class SessionReviewPage extends StatefulWidget {
  final String id;
  final String name;
  const SessionReviewPage({super.key, required this.id, required this.name});
  @override
  State<SessionReviewPage> createState() => _SessionReviewPageState();
}

class _SessionReviewPageState extends State<SessionReviewPage> {
  Map<String, dynamic>? _x;
  final _n = TextEditingController(), _d = TextEditingController(), _s = TextEditingController(), _e = TextEditingController(), _t = TextEditingController(), _u = TextEditingController();
  final Map<String, TextEditingController> _mt = {'attendance': TextEditingController(text: '10'), 'attitude': TextEditingController(), 'soft_skills': TextEditingController(), 'performance': TextEditingController(), 'revision': TextEditingController(), 'compliance': TextEditingController()};
  RouteData _route = RouteData();
  List<TextEditingController> _cells = [];
  List<Map<String, dynamic>> _flags = [];
  List<Map<String, dynamic>> _prev = [];
  final List<_Rv> _rv = [];
  String _msg = '';
  bool _busy = false, _rvLoaded = false;
  Timer? _saveT;
  String? _lastDraftStr;

  @override
  void initState() {
    super.initState();
    _load();
    _saveT = Timer.periodic(const Duration(seconds: 2), (_) => _autoTick());
  }

  @override
  void dispose() {
    _saveT?.cancel();
    super.dispose();
  }

  /// ملخص كل حاجة في الشاشة دي عشان نحفظها automatic (مسودة) من غير ما ندوس "اعتمد".
  Map<String, dynamic> _draftMap() => {
        'n': _n.text, 'd': _d.text, 's': _s.text, 'e': _e.text, 't': _t.text, 'u': _u.text,
        'mt': {for (final k in _mt.keys) k: _mt[k]!.text},
        'cells': _cells.map((c) => c.text).toList(),
        'route': {'style': _route.style, 'items': _route.items.map((c) => c.text).toList(), 'done': _route.done.map((c) => c.text).toList()},
        'rv': _rv.map((q) => {'on': q.on, 'source': q.source, 'ref': q.ref, 'subject': q.sc.text, 'content': q.cc.text}).toList(),
      };

  void _autoTick() {
    if (_x == null || _busy) return;
    final m = _draftMap();
    final s = jsonEncode(m);
    if (s == _lastDraftStr) return;
    _lastDraftStr = s;
    Adm.patch('session_live?id=eq.${widget.id}', {'draft': m}).catchError((_) {});
  }

  Future<void> _load() async {
    try {
      final r = await Adm.get('session_live?select=*&id=eq.${widget.id}');
      if (r is! List || r.isEmpty) {
        if (mounted) Navigator.of(context).pop();
        return;
      }
      final x = Map<String, dynamic>.from(r[0] as Map);
      _x = x;
      final draftRaw = x['draft'];
      final dm = draftRaw is Map ? Map<String, dynamic>.from(draftRaw) : null;

      _n.text = ss(dm?['n']).isNotEmpty ? ss(dm?['n']) : ss(x['session_number']);
      if (int.tryParse(_n.text.trim()) == null || _n.text.trim() == '0') {
        // no number yet: continue from the trainee's last recorded session
        try {
          final l = await Adm.get('daily_supply?select=session_number&trainee_id=eq.${x['trainee_id']}&order=session_number.desc&limit=1');
          _n.text = '${((l is List && l.isNotEmpty) ? (int.tryParse(ss(l[0]['session_number'])) ?? 0) : 0) + 1}';
        } catch (_) {}
      }
      _d.text = ss(dm?['d']).isNotEmpty ? ss(dm?['d']) : ss(x['day']);
      _s.text = ss(dm?['s']).isNotEmpty ? ss(dm?['s']) : t5(x['start_time']);
      _e.text = ss(dm?['e']).isNotEmpty ? ss(dm?['e']) : t5(x['end_time']);
      if (_e.text.isEmpty) { final n = DateTime.now(); _e.text = '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}'; }
      _t.text = dm != null ? ss(dm['t']) : ss(x['title']);
      _u.text = dm != null ? ss(dm['u']) : ss(x['sub_title']);
      if (dm?['mt'] is Map) {
        (dm!['mt'] as Map).forEach((k, v) { if (_mt.containsKey(k)) _mt[k]!.text = ss(v); });
      }
      if (dm?['route'] is Map) {
        _route = RouteData.from(dm!['route']);
      } else {
        try {
          final rr = await Adm.get('daily_supply?select=route&trainee_id=eq.${x['trainee_id']}&supply_date=eq.${x['day']}&limit=1');
          if (rr is List && rr.isNotEmpty && rr[0]['route'] != null) _route = RouteData.from(rr[0]['route']);
        } catch (_) {}
      }
      if (dm?['cells'] is List) {
        _cells = (dm!['cells'] as List).map((c) => TextEditingController(text: ss(c))).toList();
      } else {
        final cells = ((x['summary'] is Map ? (x['summary'] as Map)['cells'] : null) as List?) ?? [];
        _cells = cells.map((c) => TextEditingController(text: ss(c))).toList();
      }
      if (dm?['rv'] is List) {
        final out = (dm!['rv'] as List).map((e) {
          final mm = Map<String, dynamic>.from(e as Map);
          final q = _Rv()
            ..on = mm['on'] != false
            ..source = ss(mm['source'])
            ..ref = mm['ref'] == null ? null : ss(mm['ref']);
          q.sc.text = ss(mm['subject']);
          q.cc.text = ss(mm['content']);
          return q;
        }).toList();
        _rv.addAll(out);
        _rvLoaded = true;
      }
      if (mounted) setState(() {});
      _lastDraftStr = jsonEncode(_draftMap());
      _loadExtras(x, buildRv: dm?['rv'] is! List);
    } catch (e) {
      if (mounted) setState(() => _msg = '❌ $e');
    }
  }

  String _plain(String v) => v.replaceAll(RegExp(r'<\s*br\s*/?>|</(p|div|li)>', caseSensitive: false), '\n').replaceAll(RegExp(r'<[^>]+>'), '').replaceAll('&nbsp;', ' ');

  Future<void> _loadExtras(Map<String, dynamic> x, {bool buildRv = true}) async {
    final tid = x['trainee_id'], day = x['day'];
    try {
      final f = await Adm.get('trainer_flags?select=id,note,kind&trainee_id=eq.$tid&done=eq.false&order=id.desc');
      if (f is List && mounted) setState(() => _flags = f.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (_) {}
    try {
      final pv = await Adm.get('review_items?select=subject,content,day&trainee_id=eq.$tid&day=lt.$day&order=day.desc,id.asc&limit=30');
      if (pv is List && pv.isNotEmpty) {
        final d0 = ss(pv.first['day']);
        if (mounted) setState(() => _prev = pv.where((e) => ss(e['day']) == d0).map((e) => Map<String, dynamic>.from(e as Map)).toList());
      }
    } catch (_) {}
    if (!buildRv) { if (mounted) setState(() => _rvLoaded = true); return; }
    final out = <_Rv>[];
    try {
      final dn = await Adm.get('dandana_items?select=id,text&trainee_id=eq.$tid&sent_on=eq.$day');
      for (final d in (dn as List? ?? [])) {
        out.add(_Rv()..source = 'dandana'..ref = ss(d['id'])..subject = 'دندنة'..content = ss(d['text']));
      }
      final nt = await Adm.get('trainee_notes?select=list_key,text&trainee_id=eq.$tid&entry_date=eq.$day&deleted_at=is.null');
      for (final n in (nt as List? ?? [])) {
        if (n['list_key'] == 'qol') {
          for (var l in _plain(ss(n['text'])).split('\n')) {
            l = l.trim();
            if (l.isEmpty) continue;
            final en = l.split('|').first.trim();
            if (en.isNotEmpty) out.add(_Rv()..source = 'ydict'..ref = en..subject = 'قاموسك'..content = en);
          }
        } else {
          var t = _plain(ss(n['text'])).replaceAll(RegExp(r'\s+'), ' ').trim();
          if (t.length > 60) t = t.substring(0, 60);
          if (t.isNotEmpty) out.add(_Rv()..source = 'resources'..subject = 'الموارد'..content = t);
        }
      }
    } catch (_) {}
    for (final q in out) {
      q.sc.text = q.subject;
      q.cc.text = q.content;
    }
    if (mounted) {
      setState(() {
        _rv.addAll(out);
        _rvLoaded = true;
      });
    }
  }

  Future<void> _approve() async {
    final x = _x!;
    final st = _s.text.trim(), en = _e.text.trim(), day = _d.text.trim(), no = int.tryParse(_n.text.trim()) ?? 0;
    void warn(String m) {
      setState(() => _msg = '⚠ $m');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    }
    if (st.isEmpty || en.isEmpty || day.isEmpty || no < 1) {
      warn('اكتب الرقم والتاريخ والبداية والنهاية');
      return;
    }
    final mins = minsBetween(st, en);
    if (mins == 0) {
      warn('النهاية لازم تبقى بعد البداية');
      return;
    }
    setState(() {
      _busy = true;
      _msg = 'جاري الحفظ…';
    });
    final tid = x['trainee_id'];
    try {
      final ex = await Adm.get('daily_supply?select=id&trainee_id=eq.$tid&supply_date=eq.$day&limit=1');
      final body = {'session_number': no, 'session_title': _t.text.isEmpty ? null : _t.text, 'sub_title': _u.text.isEmpty ? null : _u.text, 'start_time': st, 'end_time': en, 'total_minutes': mins, 'parts_count': 1, 'session_type': 'mono', 'route': _route.toJson()};
      if (ex is List && ex.isNotEmpty) {
        await Adm.patch('daily_supply?id=eq.${ex[0]['id']}', body);
      } else {
        await Adm.post('daily_supply', {'trainee_id': tid, 'supply_date': day, ...body});
      }
      // verify the session really exists in the database before going on
      final chk = await Adm.get('daily_supply?select=id,total_minutes&trainee_id=eq.$tid&supply_date=eq.$day&limit=1');
      if (chk is! List || chk.isEmpty) throw 'الجلسة ما اتسجّلتش في قاعدة البيانات، جرّب تاني';
      final fin = _cells.map((c) => c.text.trim()).where((c) => c.isNotEmpty).toList();
      final mt = <String, num>{};
      _mt.forEach((k, c) {
        if (c.text.trim().isNotEmpty) mt[k] = (num.tryParse(c.text.trim()) ?? 0).clamp(0, 10);
      });
      if (mt.isNotEmpty) {
        final ex2 = await Adm.get('daily_supply?select=id&trainee_id=eq.$tid&supply_date=eq.$day&limit=1');
        final mb = <String, dynamic>{...mt};
        if (mt.containsKey('revision')) { mb['revision'] = '${mt['revision']}'; mb['revision_manual'] = true; }
        if (ex2 is List && ex2.isNotEmpty) await Adm.patch('daily_supply?id=eq.${ex2[0]['id']}', mb);
      }
      final nx = _flags.where((f) => f['kind'] == 'next').map((f) => ss(f['note'])).where((s) => s.isNotEmpty).join(' · ');
      final prev = x['summary'] is Map ? Map<String, dynamic>.from(x['summary'] as Map) : <String, dynamic>{};
      await Adm.patch('session_live?id=eq.${widget.id}', {
        'status': 'done',
        'session_number': no,
        'title': _t.text,
        'sub_title': _u.text,
        'summary': {...prev, 'cells': fin, 'metrics': mt, 'next': nx},
        'draft': null,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      try {
        final sent = _rv.where((q) => q.on && q.cc.text.trim().isNotEmpty).map((q) => {'trainee_id': tid, 'session_id': widget.id, 'day': day, 'source': q.source, 'ref': q.ref, 'subject': q.sc.text.trim().isEmpty ? null : q.sc.text.trim(), 'content': q.cc.text.trim()}).toList();
        if (sent.isNotEmpty) {
          await Adm.post('review_items', sent);
          await Adm.post('notifications', [
            {'trainee_id': tid, 'kind': 'badge', 'title': 'مراجعة', 'body': '', 'meta': {'category': 'general', 'persist': '24h', 'silent': true, 'badge': {'compass': 1}}}
          ]);
        }
      } catch (e) {
        _msg = '⚠ الجلسة اتحفظت بس المراجعة ما اتبعتتش: $e';
      }
      try {
        await Adm.rpc('admin_session_sync', {'p_tid': tid});
      } catch (_) {}
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _msg = '❌ $e';
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('❌ $e')));
      }
    }
  }

  Future<void> _drop() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        title: const Text('تمسح الجلسة دي خالص؟', style: TextStyle(color: Th.cream)),
        content: const Text('مش هتتحسب في أي حاجة.', style: TextStyle(color: kInk2)),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('امسح', style: TextStyle(color: Color(0xFFEF4444))))],
      ),
    );
    if (ok != true) return;
    try {
      await SessionOps.drop(widget.id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _msg = '❌ $e');
    }
  }

  Widget _f(String label, TextEditingController c, {TextInputType? kb, double? w, bool ltr = false}) {
    final f = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: kInk2, fontSize: 12)),
        const SizedBox(height: 3),
        TextField(controller: c, keyboardType: kb, textDirection: ltr ? TextDirection.ltr : null, style: const TextStyle(color: Th.cream), decoration: _dec()),
      ]),
    );
    return w == null ? f : SizedBox(width: w, child: f);
  }

  InputDecoration _dec([String? hint]) => InputDecoration(isDense: true, hintText: hint, hintStyle: const TextStyle(color: kInk2), filled: true, fillColor: const Color(0x14FFFFFF), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd)));

  Widget _btn(String t, VoidCallback? f, {bool ac = false, bool danger = false}) => GestureDetector(
        onTap: _busy ? null : f,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: ac ? kAc : Colors.transparent, borderRadius: BorderRadius.circular(13), border: ac ? null : Border.all(color: kGbd)),
          child: Text(t, style: TextStyle(fontWeight: FontWeight.w800, color: ac ? const Color(0xFF04231A) : (danger ? const Color(0xFFEF4444) : Th.cream))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final x = _x;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Th.cream, title: Text('مراجعة الجلسة · ${widget.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
      body: x == null
          ? Center(child: _msg.isEmpty ? const CircularProgressIndicator(color: Th.cream) : Text(_msg, style: const TextStyle(color: Color(0xFFFF8A8A))))
          : ListView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 40), children: [
              if (x['auto_closed'] == true) const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('· اتقفلت تلقائي عند الساعة', style: TextStyle(color: Color(0xFFF59E0B)))),
              Wrap(spacing: 10, children: [_f('رقم الجلسة', _n, kb: TextInputType.number, w: 150), _f('التاريخ', _d, w: 150, ltr: true), _f('البداية', _s, w: 150, ltr: true), _f('النهاية', _e, w: 150, ltr: true)]),
              _f('العنوان (من البوصلة، عدّله لو عايز)', _t),
              _f('العنوان الفرعي', _u),
              if (_prev.isNotEmpty) ...[
                Text('📋 كان مطلوب منه في الجلسة اللي فاتت (${ss(_prev.first['day'])}) — اسأله وقيّمه تحت في Review و Compliance', style: const TextStyle(color: kInk2, fontSize: 12)),
                for (final e in _prev) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• ${ss(e['subject']).isEmpty ? '' : '${ss(e['subject'])}: '}${ss(e['content'])}', style: const TextStyle(color: Th.cream, fontSize: 13))),
                const SizedBox(height: 12),
              ],
              const Text('Metrics (من 10)', style: TextStyle(color: kInk2, fontSize: 12)),
              const SizedBox(height: 4),
              Wrap(spacing: 10, children: [for (final e in {'attendance': 'Attendance', 'attitude': 'Attitude', 'soft_skills': 'Soft skills', 'performance': 'Performance', 'revision': 'Review (المراجعة)', 'compliance': 'Compliance (الالتزام)'}.entries) _f(e.value, _mt[e.key]!, kb: const TextInputType.numberWithOptions(decimal: true), w: 150)]),
              const SizedBox(height: 6),
              Theme(data: Theme.of(context).copyWith(dividerColor: Colors.transparent), child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                collapsedIconColor: kInk2, iconColor: Th.cream,
                title: const Text('📒 Log الجلسة (ليك بس، الطالب مش بيشوفه)', style: TextStyle(color: Th.cream, fontSize: 13, fontWeight: FontWeight.w700)),
                children: [

                  if (_cells.isEmpty) const Hint('مفيش حاجة مسجّلة. ضيف بإيدك.'),
                  for (var k = 0; k < _cells.length; k++)
                    Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [Expanded(child: TextField(controller: _cells[k], style: const TextStyle(color: Th.cream), decoration: _dec())), IconButton(onPressed: () => setState(() => _cells.removeAt(k)), icon: const Icon(Icons.close, color: kInk2, size: 18))])),
                  TextButton(onPressed: () => setState(() => _cells.add(TextEditingController())), child: const Text('+ ضيف خلية')),
                ])),
              const Divider(color: kGbd),
              RouteEditor(data: _route),
              const SizedBox(height: 6),
              const Text('⚠ خد بالك · ➡ المرة الجاية (اللي سجّلته أثناء الجلسة)', style: TextStyle(color: kInk2, fontSize: 12)),
              if (_flags.isEmpty) const Hint('مفيش حاجة متسجّلة. بتضيفها من زرار ⚠ جوّه الجلسة.'),
              for (final f in _flags) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text('${f['kind'] == 'next' ? '➡ المرة الجاية: ' : '⚠ '}${ss(f['note']).isEmpty ? '(صوت)' : ss(f['note'])}', style: const TextStyle(color: Th.cream, fontSize: 13))),
              const SizedBox(height: 12),
              const Text('📌 يراجع على إيه؟ (بتروح للطالب في البوصلة بعد ما تعتمد)', style: TextStyle(color: kInk2, fontSize: 12)),
              if (!_rvLoaded) const Hint('جاري تحميل اللي اتضاف النهارده…'),
              if (_rvLoaded && _rv.isEmpty) const Hint('مفيش حاجة اتضافت النهارده. ضيف بإيدك.'),
              for (var k = 0; k < _rv.length; k++)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(children: [
                    Checkbox(value: _rv[k].on, activeColor: kAc, onChanged: (v) => setState(() => _rv[k].on = v ?? false)),
                    SizedBox(width: 92, child: TextField(controller: _rv[k].sc, style: const TextStyle(color: Th.cream), decoration: _dec('الموضوع'))),
                    const SizedBox(width: 6),
                    Expanded(child: TextField(controller: _rv[k].cc, style: const TextStyle(color: Th.cream), decoration: _dec('المحتوى'))),
                    IconButton(onPressed: () => setState(() => _rv.removeAt(k)), icon: const Icon(Icons.close, color: kInk2, size: 18)),
                  ]),
                ),
              TextButton(onPressed: () => setState(() => _rv.add(_Rv())), child: const Text('+ ضيف خلية (موضوع + محتوى)')),
              if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_msg, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700))),
              Wrap(spacing: 8, runSpacing: 8, children: [_btn('اعتمد الجلسة', _approve, ac: true), _btn('امسح الجلسة', _drop, danger: true), _btn('بعدين', () => Navigator.of(context).pop())]),
            ]),
    );
  }
}
