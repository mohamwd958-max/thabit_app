import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

const _pal = [Color(0xFF2563EB), Color(0xFF7C3AED), Color(0xFFDB2777), Color(0xFFD97706), Color(0xFF0D9488), Color(0xFF65A30D), Color(0xFFDC2626), Color(0xFF0891B2)];
const _actionLabel = {'add': '➕ اتضاف', 'remove': '➖ اتشال', 'create': '🆕 اتعمل وانضاف', 'rename': '✏️ تغيير اسم', 'note': '📝 ملاحظة'};

/// Writes one line of the batch log (best effort, like the website).
Future<void> waveLog(int wave, String action, Map? r, String? comment, int? before, int? after) async {
  try {
    await Adm.post('wave_log', {'wave_id': wave, 'action': action, 'trainee_id': r?['id'], 'trainee_name': r?['trainee'], 'comment': (comment == null || comment.isEmpty) ? null : comment, 'before_n': before, 'after_n': after});
  } catch (_) {}
}

/// Dashboard > Waves (Batches): groups of trainees, add / remove members, rename, notes and a log.
class WavesTab extends StatefulWidget {
  const WavesTab({super.key});
  @override
  State<WavesTab> createState() => _WavesTabState();
}

class _WavesTabState extends State<WavesTab> {
  List<Map<String, dynamic>>? _waves;
  List<Map<String, dynamic>> _stu = [];
  List<Map<String, dynamic>> _wl = [];
  final Set<int> _open = {}, _logOn = {};
  final Map<int, List<Map<String, dynamic>>?> _log = {};
  final Set<String> _pick = {};
  final _cm = TextEditingController(), _rn = TextEditingController();
  final Map<int, TextEditingController> _seatsC = {}, _joinedC = {}, _noteC = {};
  int? _addTo, _rename;
  String _msg = '', _err = '';
  bool _wlOpen = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  int? _wid(Map r) => r['wave_id'] == null ? null : nn(r['wave_id']).toInt();
  List<Map<String, dynamic>> _members(int id) => _stu.where((s) => _wid(s) == id).toList();

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        Adm.get('waves?select=*&order=id.asc'),
        Adm.get('basic_info?select=id,trainee,wave_id,status_as_of_today&order=trainee.asc'),
        Adm.get('waitlist?select=*&order=id.asc'),
      ]);
      if (!mounted) return;
      setState(() {
        _waves = (r[0] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _stu = (r[1] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _wl = (r[2] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        for (final w in _waves!) {
          final id = nn(w['id']).toInt();
          _seatsC.putIfAbsent(id, () => TextEditingController()).text = w['seats'] == null ? '' : '${nn(w['seats']).toInt()}';
          _joinedC.putIfAbsent(id, () => TextEditingController()).text = w['joined'] == null ? '' : '${nn(w['joined']).toInt()}';
          _noteC.putIfAbsent(id, () => TextEditingController()).text = ss(w['avail_note']);
        }
        _err = '';
      });
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  Future<void> _saveAvail(int id) async {
    await _run(() async {
      await Adm.patch('waves?id=eq.$id', {
        'seats': int.tryParse(_seatsC[id]?.text.trim() ?? ''),
        'joined': int.tryParse(_joinedC[id]?.text.trim() ?? ''),
        'avail_note': _noteC[id]?.text.trim().isEmpty == true ? null : _noteC[id]?.text.trim(),
      });
      _msg = 'اتحفظ ✓';
      await _load();
    });
  }

  Future<void> _toggleFull(int id, bool v) async {
    await _run(() async {
      await Adm.patch('waves?id=eq.$id', {'force_full': v});
      await _load();
    });
  }

  Future<void> _waOpen(String raw) async {
    var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.isEmpty) return;
    if (d.startsWith('00')) d = d.substring(2);
    if (d.startsWith('0')) d = '20${d.substring(1)}';
    try {
      await launchUrl(Uri.parse('https://wa.me/$d'), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر فتح واتساب: $e')));
    }
  }

  Future<void> _wlSetStatus(int id, String status) async {
    await _run(() async {
      await Adm.patch('waitlist?id=eq.$id', {'status': status, 'decided_at': status == 'waiting' ? null : DateTime.now().toUtc().toIso8601String(), if (status == 'notified') 'notified_at': DateTime.now().toUtc().toIso8601String()});
      await _load();
    });
  }

  Future<void> _loadLog(int id) async {
    try {
      final r = await Adm.get('wave_log?select=*&wave_id=eq.$id&order=at.desc,id.desc&limit=300');
      _log[id] = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      _log[id] = [];
    }
    if (mounted) setState(() {});
  }

  Future<String?> _ask(String title, {String hint = ''}) async {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        title: Text(title, style: const TextStyle(color: Th.cream, fontSize: 16)),
        content: TextField(controller: c, autofocus: true, style: const TextStyle(color: Th.cream), decoration: InputDecoration(hintText: hint)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('تأكيد'))],
      ),
    );
  }

  Future<void> _setWave(Map<String, dynamic> r, int? w, String comment) async {
    final old = _wid(r);
    int bN(int? x) => x == null ? 0 : _members(x).length;
    final b0 = bN(w ?? old);
    await Adm.patch('basic_info?id=eq.${Uri.encodeComponent('${r['id']}')}', {'wave_id': w});
    r['wave_id'] = w;
    if (w != null) {
      await waveLog(w, 'add', r, comment, b0, b0 + 1);
    } else if (old != null) {
      await waveLog(old, 'remove', r, comment, b0, b0 - 1);
    }
    _log.remove(w ?? old);
  }

  Future<void> _run(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => _msg = '❌ $e');
    }
  }

  Widget _small(String t, VoidCallback f, {bool ac = false}) => GestureDetector(
        onTap: f,
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: ac ? kAc : Colors.transparent, borderRadius: BorderRadius.circular(12), border: ac ? null : Border.all(color: kGbd)), child: Text(t, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: ac ? const Color(0xFF04231A) : Th.cream))),
      );

  String _when(dynamic v) {
    final d = DateTime.tryParse(ss(v))?.toLocal();
    return d == null ? '' : '${d.day}/${d.month} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  Widget _card(Map<String, dynamic> w, bool isActive) {
    final id = nn(w['id']).toInt(), m = _members(id), op = _open.contains(id), col = _pal[id % _pal.length];
    final free = _stu.where((s) => _wid(s) == null).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: isActive ? const Color(0x14FFFFFF) : col.withOpacity(0.1), borderRadius: BorderRadius.circular(18), border: Border(left: BorderSide(color: isActive ? kAc : col, width: 5), top: const BorderSide(color: kGbd), right: const BorderSide(color: kGbd), bottom: const BorderSide(color: kGbd))),
      child: Opacity(
        opacity: isActive ? 1 : 0.85,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GestureDetector(onTap: () => setState(() => op ? _open.remove(id) : _open.add(id)), behavior: HitTestBehavior.opaque, child: Text('${op ? '▾ ' : '▸ '}${ss(w['name'])}  (${m.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: Th.cream))),
          if (op) ...[
            if (_rename == id) Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [Expanded(child: TextField(controller: _rn, style: const TextStyle(color: Th.cream))), const SizedBox(width: 8), _small('حفظ', () => _run(() async {
                  final v = _rn.text.trim();
                  if (v.isEmpty) return;
                  await Adm.patch('waves?id=eq.$id', {'name': v});
                  await waveLog(id, 'rename', null, 'الاسم الجديد: $v', m.length, m.length);
                  _rename = null;
                  await _load();
                }), ac: true)])),
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(12), border: Border.all(color: kGbd)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    const Text('المقاعد', style: TextStyle(color: kInk2, fontSize: 12)),
                    const SizedBox(width: 6),
                    SizedBox(width: 56, child: TextField(controller: _seatsC[id], keyboardType: TextInputType.number, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6)))),
                    const SizedBox(width: 14),
                    const Text('اللي دخلوا', style: TextStyle(color: kInk2, fontSize: 12)),
                    const SizedBox(width: 6),
                    SizedBox(width: 56, child: TextField(controller: _joinedC[id], keyboardType: TextInputType.number, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6)))),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => _toggleFull(id, !(w['force_full'] == true)),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(color: w['force_full'] == true ? const Color(0xFFEF4444) : Colors.transparent, border: Border.all(color: w['force_full'] == true ? const Color(0xFFEF4444) : kGbd), borderRadius: BorderRadius.circular(10)),
                        child: Text(w['force_full'] == true ? 'مقفول يدويًا' : 'متاح', style: TextStyle(color: w['force_full'] == true ? Colors.white : kInk2, fontWeight: FontWeight.w800, fontSize: 11.5)),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  TextField(controller: _noteC[id], style: const TextStyle(color: Th.cream), decoration: const InputDecoration(isDense: true, hintText: 'ملحوظة الأوقات المتاحة (اختياري)', hintStyle: TextStyle(color: kInk2))),
                  const SizedBox(height: 8),
                  Align(alignment: AlignmentDirectional.centerStart, child: _small('حفظ المقاعد', () => _saveAvail(id), ac: true)),
                ]),
              ),
            ),
            if (m.isEmpty) const Hint('مفيش متدربين هنا لسه.'),
            for (final s in m)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: kGbd))),
                child: Row(children: [
                  Expanded(child: Text(ss(s['trainee']), style: const TextStyle(color: Th.cream))),
                  IconButton(
                    onPressed: () async {
                      final cm = await _ask('تشيل «${s['trainee']}» من الـBatch. تعليق (اختياري):');
                      if (cm == null) return;
                      await _run(() async {
                        await _setWave(s, null, cm.trim());
                        if (mounted) setState(() {});
                      });
                    },
                    icon: const Icon(Icons.close, size: 18, color: kInk2),
                  ),
                ]),
              ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _small('+ إضافة متدربين', () => setState(() {
                    _addTo = id;
                    _pick.clear();
                    _cm.clear();
                    _msg = '';
                  })),
              _small('تعديل الاسم', () => setState(() {
                    _rename = id;
                    _rn.text = ss(w['name']);
                  })),
              _small('+ ملاحظة', () async {
                final cm = await _ask('ملاحظة على الـBatch:');
                if (cm == null || cm.trim().isEmpty) return;
                await _run(() async {
                  await waveLog(id, 'note', null, cm.trim(), m.length, m.length);
                  if (_logOn.contains(id)) await _loadLog(id);
                });
              }),
              _small('Log', () async {
                setState(() {
                  _logOn.contains(id) ? _logOn.remove(id) : _logOn.add(id);
                  _open.add(id);
                });
                if (_logOn.contains(id) && _log[id] == null) await _loadLog(id);
              }, ac: _logOn.contains(id)),
            ]),
            if (_addTo == id)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: kGbd)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('اختار المتدربين', style: TextStyle(fontWeight: FontWeight.w800, color: Th.cream)),
                  if (free.isEmpty) const Hint('كل المتدربين متوزّعين على Batches بالفعل. شيل واحد من wave علشان تقدر تضيفه هنا.'),
                  for (final s in free) CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, activeColor: kAc, value: _pick.contains('${s['id']}'), onChanged: (v) => setState(() => v == true ? _pick.add('${s['id']}') : _pick.remove('${s['id']}')), title: Text(ss(s['trainee']), style: const TextStyle(color: Th.cream))),
                  if (free.isNotEmpty) TextField(controller: _cm, maxLength: 300, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'تعليق (اختياري)', counterText: '')),
                  const SizedBox(height: 8),
                  Row(children: [
                    if (free.isNotEmpty)
                      _small('إضافة المحدّدين', () => _run(() async {
                            final sel = free.where((s) => _pick.contains('${s['id']}')).toList();
                            if (sel.isEmpty) return;
                            for (final s in sel) {
                              await _setWave(s, id, _cm.text.trim());
                            }
                            _addTo = null;
                            _msg = 'اتضاف ${sel.length} ✓';
                            if (mounted) setState(() {});
                          }), ac: true),
                    const SizedBox(width: 8),
                    _small(free.isEmpty ? 'قفل' : 'إلغاء', () => setState(() => _addTo = null)),
                  ]),
                ]),
              ),
            if (_logOn.contains(id))
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: kGbd)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Log · ${w['name']}', style: const TextStyle(fontWeight: FontWeight.w800, color: Th.cream)),
                  if (_log[id] == null) const Hint('جاري التحميل…') else if (_log[id]!.isEmpty) const Hint('مفيش حاجة اتسجلت لسه.'),
                  for (final l in _log[id] ?? [])
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: kGbd))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${_actionLabel[l['action']] ?? l['action']} ${ss(l['trainee_name'])}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700)),
                        Text('${_when(l['at'])}${(l['before_n'] != null && l['after_n'] != null && l['action'] != 'note' && l['action'] != 'rename') ? ' · كان ${l['before_n']} ← بقى ${l['after_n']}' : ''}', style: const TextStyle(color: kInk2, fontSize: 11.5)),
                        if (ss(l['comment']).isNotEmpty) Text('💬 ${l['comment']}', style: const TextStyle(color: kInk2, fontSize: 12.5)),
                      ]),
                    ),
                ]),
              ),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ws = _waves;
    final sorted = ws == null ? <Map<String, dynamic>>[] : (List<Map<String, dynamic>>.from(ws)..sort((a, b) => nn(b['id']).compareTo(nn(a['id']))));
    final active = sorted.where((w) => _members(nn(w['id']).toInt()).isNotEmpty).toList();
    final un = _stu.where((s) => _wid(s) == null).toList();
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 30), children: [
        if (_err.isNotEmpty) Text('❌ $_err', style: const TextStyle(color: Color(0xFFFF8A8A))),
        if (ws == null && _err.isEmpty) const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator(color: Th.cream))),
        if (ws != null) ...[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _small('+ Add wave', () => _run(() async {
                  final id = (ws.isEmpty ? -1 : ws.map((w) => nn(w['id']).toInt()).reduce((a, b) => a > b ? a : b)) + 1;
                  await Adm.post('waves', {'id': id, 'name': 'Batch $id', 'seats': 11, 'visible': false});
                  _msg = 'اتضافت Batch $id (مش ظاهرة للمتقدمين لحد ما تفعّلها من Updates ← Batch)';
                  await _load();
                }), ac: true),
          ),
          if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg, style: const TextStyle(color: Th.cream, fontSize: 13))),
          const SizedBox(height: 12),
          for (final w in sorted) _card(w, active.isNotEmpty && active.first['id'] == w['id']),
          if (un.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 6), child: Text('بدون Batch (${un.length})', style: const TextStyle(color: kInk2, fontWeight: FontWeight.w800, fontSize: 13))),
            ACard(children: [for (final s in un) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(ss(s['trainee']), style: const TextStyle(color: Th.cream)))]),
          ],
          const SizedBox(height: 18),
          _waitlistSection(sorted),
        ],
      ]),
    );
  }

  Widget _waitlistSection(List<Map<String, dynamic>> waves) {
    String waveName(dynamic id) => waves.firstWhere((w) => w['id'] == id, orElse: () => {}) ['name'] ?? '—';
    final active = _wl.where((e) => e['status'] == 'waiting' || e['status'] == 'notified').toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GestureDetector(
        onTap: () => setState(() => _wlOpen = !_wlOpen),
        behavior: HitTestBehavior.opaque,
        child: Row(children: [
          Text('${_wlOpen ? '▾' : '▸'} قائمة الانتظار (${active.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: Th.cream)),
        ]),
      ),
      if (_wlOpen) ...[
        const SizedBox(height: 8),
        if (_wl.isEmpty) const Hint('مفيش حد على قائمة الانتظار دلوقتي.'),
        for (final e in _wl)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: kGbd)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: kAc, borderRadius: BorderRadius.circular(99)), child: Text('#${e['id']}', style: const TextStyle(color: Color(0xFF04231A), fontWeight: FontWeight.w900, fontSize: 12))),
                const SizedBox(width: 8),
                Expanded(child: Text(ss(e['name']), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 14))),
                Text(waveName(e['wave_id']), style: const TextStyle(color: kInk2, fontSize: 12)),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(child: Text(ss(e['phone']), style: const TextStyle(color: kInk2, fontSize: 12.5))),
                IconButton(onPressed: () { Clipboard.setData(ClipboardData(text: ss(e['phone']))); }, icon: const Icon(Icons.copy, size: 16, color: kInk2), tooltip: 'نسخ الرقم'),
                IconButton(onPressed: () => _waOpen(ss(e['phone'])), icon: const Icon(Icons.chat, size: 18, color: Color(0xFF25D366)), tooltip: 'واتساب'),
              ]),
              Text('حالته: ${{'waiting': 'في الانتظار', 'notified': 'اتبعتله إشعار', 'joined': 'انضم', 'cancelled': 'اتلغى'}[e['status']] ?? e['status']}', style: const TextStyle(color: kInk2, fontSize: 11.5)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 6, children: [
                if (e['status'] != 'notified') _small('في مكان، بلّغه', () => _wlSetStatus(nn(e['id']).toInt(), 'notified')),
                if (e['status'] != 'joined') _small('انضم فعلًا', () => _wlSetStatus(nn(e['id']).toInt(), 'joined'), ac: true),
                if (e['status'] != 'cancelled') _small('إلغاء', () => _wlSetStatus(nn(e['id']).toInt(), 'cancelled')),
              ]),
            ]),
          ),
      ],
    ]);
  }
}
