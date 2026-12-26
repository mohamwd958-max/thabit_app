import 'route_page.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';
import 'route_editor.dart';
import 'anchor_kit.dart';

/// Fixed order, never reordered. out = speaking (right), in = input (left).
const kBuckets = [
  ('arrange', 'الرصف', 'out', 'جملة صحيحة'),
  ('pron', 'النطق والمخارج', 'out', 'نطق صح 100%'),
  ('role', 'التقمّص', 'out', 'التلاعب بالصوت'),
  ('read', 'القراءة', 'in', ''),
  ('write', 'الكتابة', 'in', ''),
  ('listen', 'الاستماع', 'in', ''),
];

String bucketName(String k) => kBuckets.firstWhere((b) => b.$1 == k).$2;

/// "sat-sun-mon-tue-wed" → 5, "Sat till Wed" → 5, empty → 5.
int daysPerWeek(dynamic v) {
  final s = ss(v).toLowerCase();
  const names = ['sat', 'sun', 'mon', 'tue', 'wed', 'thu', 'fri'];
  final found = <int>[];
  for (final m in RegExp(r'sat|sun|mon|tue|wed|thu|fri').allMatches(s)) {
    found.add(names.indexOf(m.group(0)!));
  }
  if (found.isEmpty) return 5;
  if (s.contains('till') || s.contains(' to ')) return (found.last - found.first).abs() + 1;
  return found.toSet().length;
}

const _heat = [Color(0xFF34D399), Color(0xFFA3D63F), Color(0xFFF2C230), Color(0xFFF97316), Color(0xFFEF4444), Color(0xFFFFD9A0), Color(0xFF9FB4C7)];

/// Iron colour: one stage every 5 weeks, blended so it never jumps.
Color heatOf(int i) {
  final p = (i / 5).clamp(0.0, _heat.length - 1.001);
  final a = p.floor();
  return Color.lerp(_heat[a], _heat[a + 1], p - a)!;
}

/// Cells the time BEFORE the new curriculum takes from the battery: exactly the number of weeks the trainer typed
/// (no details inside). If only a level was entered (no weeks), it is a single marker cell, never a share of the battery.
int baseCells(double? score, int cap, [int? weeksBefore]) => (weeksBefore != null && weeksBefore > 0) ? weeksBefore.clamp(1, cap).toInt() : (score == null ? 0 : 1);

String _sc(dynamic v) {
  final d = double.tryParse(ss(v));
  if (d == null) return '';
  return d == d.roundToDouble() ? '${d.round()}' : d.toStringAsFixed(1);
}

class Battery extends StatelessWidget {
  final int weeks, cap;
  final double? baseline; // level reached before the new curriculum (0..10)
  final int? baseWeeks; // weeks that period lasted
  final VoidCallback? onBase;
  final void Function(int idx)? onTap;
  const Battery({super.key, required this.weeks, required this.cap, this.baseline, this.baseWeeks, this.onBase, this.onTap});
  @override
  Widget build(BuildContext context) {
    final bc = baseCells(baseline, cap, baseWeeks), n = cap < bc + weeks + 2 ? bc + weeks + 2 : cap;
    final bs = baseline == null ? '' : (baseline! == baseline!.roundToDouble() ? '${baseline!.round()}' : baseline!.toStringAsFixed(1));
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [
        Expanded(
          child: Container(
            height: 26,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(border: Border.all(color: const Color(0xFF55555C), width: 2), borderRadius: BorderRadius.circular(8)),
            child: Row(children: [
              if (bc > 0)
                Expanded(
                  flex: bc,
                  child: GestureDetector(
                    onTap: onBase,
                    child: Container(
                      margin: const EdgeInsets.only(right: 2),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: const Color(0xFF6B7078), borderRadius: BorderRadius.circular(4)),
                      child: bc >= 2 ? FittedBox(fit: BoxFit.scaleDown, child: Text(baseWeeks != null && baseWeeks! > 0 ? '${baseWeeks!} أسبوع · $bs/10' : '$bs/10', style: const TextStyle(color: Color(0xFFE6E2D9), fontSize: 10, fontWeight: FontWeight.w800, decoration: TextDecoration.none))) : null,
                    ),
                  ),
                ),
              for (var i = bc; i < n; i++)
                Expanded(
                  child: GestureDetector(
                    onTap: onTap == null || i >= bc + weeks ? null : () => onTap!(i - bc),
                    child: Container(margin: const EdgeInsets.symmetric(horizontal: 1.2), decoration: BoxDecoration(color: i < bc + weeks ? heatOf(i) : const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(3), boxShadow: i < bc + weeks ? [BoxShadow(color: heatOf(i).withOpacity(.4), blurRadius: 6)] : null)),
                  ),
                ),
            ]),
          ),
        ),
        Container(width: 5, height: 10, margin: const EdgeInsets.only(left: 1), decoration: const BoxDecoration(color: Color(0xFF55555C), borderRadius: BorderRadius.horizontal(right: Radius.circular(3)))),
      ]),
    );
  }
}

Future<void> showBaseline(BuildContext context, String bucket, Map? b) {
  final w = int.tryParse(ss(b?['weeks_before'])), st = _sc(b?['start_score']), end = _sc(b?['score']);
  final lines = <String>[
    if (w != null && w > 0) 'المدة قبل المنهج الجديد: $w أسبوع',
    if (st.isNotEmpty && end.isNotEmpty) 'المستوى: من $st/10 ← وصل $end/10' else if (end.isNotEmpty) 'المستوى وقتها: $end/10',
    if (ss(b?['judgment']).isNotEmpty) '\n${ss(b?['judgment'])}',
  ];
  return showDialog<void>(
    context: context,
    builder: (d) => AlertDialog(
      backgroundColor: const Color(0xFF1B1B1F),
      title: Text('${bucketName(bucket)} — قبل المنهج الجديد', style: const TextStyle(color: Th.cream, fontSize: 15)),
      content: Text(lines.isEmpty ? 'مفيش بيانات متسجّلة.' : lines.join('\n'), style: const TextStyle(color: kInk2, height: 1.7)),
      actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('تمام'))],
    ),
  );
}

/// Old / New switch inside the student's "المنهج" tab. The old one stays fully usable until disabled.
class CurSwitch extends StatefulWidget {
  final Map<String, dynamic> row;
  final Widget old;
  const CurSwitch({super.key, required this.row, required this.old});
  @override
  State<CurSwitch> createState() => _CurSwitchState();
}

class _CurSwitchState extends State<CurSwitch> {
  bool _new = true, _off = false;
  String _cv = 'old';
  String get _id => '${widget.row['id']}';

  @override
  void initState() {
    super.initState();
    Adm.get('cur_settings?trainee_id=eq.$_id&select=old_disabled,compass_view&limit=1').then((r) {
      if (mounted && (r as List).isNotEmpty) setState(() { _off = r.first['old_disabled'] == true; _cv = ss(r.first['compass_view']) == 'new' ? 'new' : 'old'; });
    }).catchError((_) {});
  }

  /// Which compass the student sees (old one or the new bucket compass) — the student's page reads this live.
  Future<void> _setView(String v) async {
    try {
      await Adm.upsert('cur_settings?on_conflict=trainee_id', {'trainee_id': _id, 'compass_view': v, 'updated_at': DateTime.now().toUtc().toIso8601String()});
      if (mounted) setState(() => _cv = v);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _toggleOff() async {
    final v = !_off;
    try {
      await Adm.upsert('cur_settings?on_conflict=trainee_id', {'trainee_id': _id, 'old_disabled': v, 'updated_at': DateTime.now().toUtc().toIso8601String()});
      await Adm.post('cur_events', {'trainee_id': _id, 'kind': v ? 'old_disabled' : 'old_enabled'});
      if (mounted) setState(() => _off = v);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Widget _pill(String t, bool on, VoidCallback f) => Expanded(child: GestureDetector(onTap: f, child: Container(padding: const EdgeInsets.symmetric(vertical: 10), alignment: Alignment.center, decoration: BoxDecoration(color: on ? Th.cream : const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? Th.cream : kGbd)), child: Text(t, style: TextStyle(color: on ? Colors.black : Th.cream, fontWeight: FontWeight.w800, fontSize: 13.5)))));

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Padding(padding: EdgeInsets.only(bottom: 6), child: Text('البوصلة اللي بتظهر للطالب', style: TextStyle(color: kInk2, fontSize: 12, fontWeight: FontWeight.w700))),
      Directionality(textDirection: TextDirection.ltr, child: Row(children: [_pill('القديمة', _cv == 'old', () => _setView('old')), const SizedBox(width: 8), _pill('الجديدة', _cv == 'new', () => _setView('new'))])),
      const SizedBox(height: 14),
      Directionality(textDirection: TextDirection.ltr, child: Row(children: [_pill('منهج قديم', !_new, () => setState(() => _new = false)), const SizedBox(width: 8), _pill('منهج جديد', _new, () => setState(() => _new = true))])),
      const SizedBox(height: 10),
      if (_new) NewCurriculum(row: widget.row) else ...[
        Row(children: [
          Expanded(child: Text(_off ? 'القديم متعطّل (مخفي عن الطالب)' : 'القديم شغّال عند الطالب', style: TextStyle(color: _off ? const Color(0xFFF87171) : kAc, fontSize: 12.5, fontWeight: FontWeight.w700))),
          OutlinedButton(onPressed: _toggleOff, child: Text(_off ? 'Enable' : 'Disable')),
        ]),
        widget.old,
      ],
    ]);
  }
}

class NewCurriculum extends StatefulWidget {
  final Map<String, dynamic> row;
  const NewCurriculum({super.key, required this.row});
  @override
  State<NewCurriculum> createState() => _NewCurriculumState();
}

class _NewCurriculumState extends State<NewCurriculum> {
  Map<String, List<Map<String, dynamic>>> _w = {};
  Map<String, Map<String, dynamic>> _bl = {};
  Set<String> _act = {};
  bool _loading = true;
  String get _id => '${widget.row['id']}';
  int get _days => daysPerWeek(widget.row['days_a_week']);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Adm.get('cur_weeks?trainee_id=eq.$_id&order=week_no.asc&select=*') as List;
      final m = <String, List<Map<String, dynamic>>>{};
      for (final x in r) {
        m.putIfAbsent(ss((x as Map)['bucket']), () => []).add(Map<String, dynamic>.from(x));
      }
      final bl = await Adm.get('cur_baseline?trainee_id=eq.$_id&select=*') as List;
      try {
        final cs = await Adm.get('cur_settings?trainee_id=eq.$_id&select=active_buckets&limit=1') as List;
        _act = cs.isEmpty ? {} : {for (final x in ((cs.first as Map)['active_buckets'] as List? ?? [])) '$x'};
      } catch (_) {}
      if (mounted) setState(() { _w = m; _bl = {for (final x in bl) ss((x as Map)['bucket']): Map<String, dynamic>.from(x)}; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleAct(String k) async {
    final on = !_act.contains(k);
    setState(() => on ? _act.add(k) : _act.remove(k));
    try {
      await Adm.upsert('cur_settings?on_conflict=trainee_id', {'trainee_id': _id, 'active_buckets': _act.toList(), 'updated_at': DateTime.now().toUtc().toIso8601String()});
    } catch (e) {
      setState(() => on ? _act.remove(k) : _act.add(k));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Widget _card((String, String, String, String) b) {
    final n = (_w[b.$1] ?? []).length, cap = _days >= 5 ? 12 : 20, on = _act.contains(b.$1);
    return GestureDetector(
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => BucketPage(row: widget.row, bucket: b.$1, days: _days)));
        _load();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
        decoration: BoxDecoration(color: on ? const Color(0x1F22C55E) : const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? const Color(0xFF22C55E) : kGbd, width: on ? 1.6 : 1)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Directionality(textDirection: TextDirection.rtl, child: Row(children: [GestureDetector(onTap: () => _toggleAct(b.$1), child: Container(margin: const EdgeInsetsDirectional.only(end: 8), padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: on ? const Color(0xFF22C55E) : Colors.transparent, borderRadius: BorderRadius.circular(99), border: Border.all(color: on ? const Color(0xFF22C55E) : kInk2)), child: Text('Active', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: on ? Colors.black : kInk2)))), Expanded(child: Text(b.$2, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 13.5))), Text(n == 0 ? 'لسه' : '$n أسبوع', style: const TextStyle(color: kInk2, fontSize: 11.5))])),
          const SizedBox(height: 8),
          Battery(weeks: n, cap: cap, baseline: double.tryParse(ss(_bl[b.$1]?['score'])), baseWeeks: int.tryParse(ss(_bl[b.$1]?['weeks_before'])), onBase: () => showBaseline(context, b.$1, _bl[b.$1])),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
    final ins = kBuckets.where((b) => b.$3 == 'in').toList();
    final outs = kBuckets.where((b) => b.$3 == 'out').toList().reversed.toList(); // arrange sits at the bottom
    return Column(children: [
      Directionality(
        textDirection: TextDirection.ltr,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(children: [const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('مدخلات', style: TextStyle(color: kAc, fontSize: 12, fontWeight: FontWeight.w800))), ...ins.map(_card)])),
          const SizedBox(width: 10),
          Expanded(child: Column(children: [const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('مخرجات (من تحت لفوق)', style: TextStyle(color: kAc, fontSize: 12, fontWeight: FontWeight.w800))), ...outs.map(_card)])),
        ]),
      ),
      Hint('كل خانة = أسبوع. علّم Active على الباكت اللي شغالين عليه (ممكن أكتر من واحد). ${_days >= 5 ? '' : 'الطالب ده $_days أيام في الأسبوع فالبطارية أطول. '}اضغط على الباكت عشان تفتحه.'),
    ]);
  }
}

class BucketPage extends StatefulWidget {
  final Map<String, dynamic> row;
  final String bucket;
  final int days;
  const BucketPage({super.key, required this.row, required this.bucket, required this.days});
  @override
  State<BucketPage> createState() => _BucketPageState();
}

class _BucketPageState extends State<BucketPage> {
  List<Map<String, dynamic>> _w = [];
  Map<String, dynamic>? _bl;
  String get _id => '${widget.row['id']}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await Adm.get('cur_weeks?trainee_id=eq.$_id&bucket=eq.${widget.bucket}&order=week_no.asc&select=*') as List;
    final b = await Adm.get('cur_baseline?trainee_id=eq.$_id&bucket=eq.${widget.bucket}&select=*&limit=1') as List;
    if (mounted) setState(() { _w = r.map((e) => Map<String, dynamic>.from(e as Map)).toList(); _bl = b.isEmpty ? null : Map<String, dynamic>.from(b.first as Map); });
  }

  Future<void> _editBase() async {
    final wk = TextEditingController(text: ss(_bl?['weeks_before'])), s0 = TextEditingController(text: _sc(_bl?['start_score'])), s1 = TextEditingController(text: _sc(_bl?['score'])), jd = TextEditingController(text: ss(_bl?['judgment']));
    InputDecoration dec(String l, [String? h]) => InputDecoration(labelText: l, hintText: h);
    const ks = TextInputType.numberWithOptions(decimal: true);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B1F),
        title: Text('قبل المنهج الجديد — ${bucketName(widget.bucket)}', style: const TextStyle(color: Th.cream, fontSize: 15)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: wk, keyboardType: TextInputType.number, style: const TextStyle(color: Th.cream), decoration: dec('خد كام أسبوع قبل كده؟ (مثلًا 3)')),
            const SizedBox(height: 8),
            TextField(controller: s0, keyboardType: ks, style: const TextStyle(color: Th.cream), decoration: dec('مستواه لما بدأ (من 10)', 'مثلًا 3')),
            const SizedBox(height: 8),
            TextField(controller: s1, keyboardType: ks, style: const TextStyle(color: Th.cream), decoration: dec('مستواه لما وصل (من 10)', 'مثلًا 4')),
            const SizedBox(height: 8),
            TextField(controller: jd, minLines: 2, maxLines: 6, style: const TextStyle(color: Th.cream), decoration: dec('ملاحظة (الطالب هيشوفها)')),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('حفظ'))],
      ),
    );
    if (ok != true) return;
    double? num01(String t) => t.trim().isEmpty ? null : double.tryParse(t.trim().replaceAll(',', '.'));
    final a = num01(s0.text), v = num01(s1.text), w = int.tryParse(wk.text.trim());
    if ((a != null && (a < 0 || a > 10)) || (v != null && (v < 0 || v > 10))) return _toast('الدرجة لازم تكون من 0 لـ 10.');
    if (v == null) return _toast('اكتب المستوى اللي وصله.');
    try {
      await Adm.upsert('cur_baseline?on_conflict=trainee_id,bucket', {'trainee_id': _id, 'bucket': widget.bucket, 'score': v, 'start_score': a, 'weeks_before': w, 'judgment': jd.text.trim(), 'updated_at': DateTime.now().toUtc().toIso8601String()});
      await Adm.post('cur_events', {'trainee_id': _id, 'bucket': widget.bucket, 'kind': 'baseline_set', 'payload': {'score': v, 'start': a, 'weeks': w}});
      _load();
    } catch (e) {
      _toast('$e');
    }
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _add() async {
    final c = TextEditingController();
    final t = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B1F),
        title: Text('أسبوع جديد في ${bucketName(widget.bucket)}', style: const TextStyle(color: Th.cream, fontSize: 15)),
        content: TextField(controller: c, autofocus: true, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'عنوان الأسبوع (مثلًا: أصوات الحروف)')),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('إضافة'))],
      ),
    );
    if (t == null) return;
    try {
      final no = _w.isEmpty ? 1 : (num.tryParse(ss(_w.last['week_no']))?.toInt() ?? _w.length) + 1;
      await Adm.postRet('cur_weeks', {'trainee_id': _id, 'bucket': widget.bucket, 'week_no': no, 'title': t.isEmpty ? null : t, 'started_on': DateTime.now().toIso8601String().substring(0, 10)});
      await Adm.post('cur_events', {'trainee_id': _id, 'bucket': widget.bucket, 'week_no': no, 'kind': 'week_added', 'payload': {'title': t}});
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${bucketName(widget.bucket)} — ${ss(widget.row['trainee'])}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, backgroundColor: kAc, foregroundColor: Colors.black, icon: const Icon(Icons.add), label: const Text('أسبوع')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Battery(weeks: _w.length, cap: widget.days >= 5 ? 12 : 20, baseline: double.tryParse(ss(_bl?['score'])), baseWeeks: int.tryParse(ss(_bl?['weeks_before'])), onBase: () => showBaseline(context, widget.bucket, _bl), onTap: (i) async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => WeekPage(row: widget.row, week: _w[i], days: widget.days)));
          _load();
        }),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: _editBase, icon: const Icon(Icons.fact_check_outlined, size: 18), label: Text(_bl == null ? 'سجّل اللي قبل المنهج الجديد (المدة والمستوى)' : 'قبل المنهج الجديد: ${ss(_bl!['weeks_before']).isEmpty ? '' : '${_bl!['weeks_before']} أسبوع · '}${_sc(_bl!['start_score']).isEmpty ? '' : '${_sc(_bl!['start_score'])} ← '}${_sc(_bl!['score'])}/10 — تعديل')),
        OutlinedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoutePage(tid: _id, name: ss(widget.row['trainee'])))), icon: const Icon(Icons.timeline, size: 18), label: const Text('خط السير (نفس اللي برّه)')),
        const SizedBox(height: 14),
        if (_w.isEmpty) const Hint('لسه مفيش أسابيع. دوس "+ أسبوع" وابدأ.'),
        for (var i = 0; i < _w.length; i++)
          GestureDetector(
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => WeekPage(row: widget.row, week: _w[i], days: widget.days)));
              _load();
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14), border: Border(right: BorderSide(color: heatOf(baseCells(double.tryParse(ss(_bl?['score'])), widget.days >= 5 ? 12 : 20, int.tryParse(ss(_bl?['weeks_before']))) + i), width: 4), top: const BorderSide(color: kGbd), bottom: const BorderSide(color: kGbd), left: const BorderSide(color: kGbd))),
              child: Row(children: [Expanded(child: Text('أسبوع ${_w[i]['week_no']}${ss(_w[i]['title']).isEmpty ? '' : ' — ${_w[i]['title']}'}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700))), const Icon(Icons.chevron_left, color: kInk2)]),
            ),
          ),
      ]),
    );
  }
}

class WeekPage extends StatefulWidget {
  final Map<String, dynamic> row, week;
  final int days;
  const WeekPage({super.key, required this.row, required this.week, required this.days});
  @override
  State<WeekPage> createState() => _WeekPageState();
}

class _Ls {
  int no;
  bool done, open = false;
  String date;
  List<String> sdays;
  final TextEditingController plan, log, guidance;
  _Ls(this.no, this.done, String p, String l, String g, {this.date = '', this.sdays = const []})
      : plan = TextEditingController(text: p),
        log = TextEditingController(text: l),
        guidance = TextEditingController(text: g);
}

class _WeekPageState extends State<WeekPage> {
  final List<_Ls> _ls = [];
  Map<String, List<Map<String, dynamic>>> _anc = {};
  late int? _aa = int.tryParse(ss(widget.week['anchor_a'])), _ab = int.tryParse(ss(widget.week['anchor_b']));
  late final TextEditingController _title = TextEditingController(text: ss(widget.week['title']));
  late bool _active = widget.week['active'] == true, _wdone = widget.week['done'] == true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await Adm.get('cur_days?week_id=eq.${widget.week['id']}&order=day_no.asc&select=*') as List;
    _ls.clear();
    for (final x in r) {
      final m = x as Map;
      _ls.add(_Ls(num.tryParse(ss(m['day_no']))?.toInt() ?? _ls.length + 1, m['done'] == true, ss(m['plan']), ss(m['log']), ss(m['guidance']), date: ss(m['day_date']), sdays: [for (final d in (m['session_days'] as List? ?? [])) '$d']));
    }
    await _pullRoute();
    await _loadAnc();
    if (_ls.isEmpty) _ls.add(_Ls(1, false, '', '', ''));
    if (mounted) setState(() => _loading = false);
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Map<String, dynamic>? _anchorById(int? id) {
    if (id == null) return null;
    for (final l in _anc.values) {
      for (final a in l) {
        if ('${a['id']}' == '$id') return a;
      }
    }
    return null;
  }

  Future<void> _pick(bool first) async {
    final all = [for (final e in _anc.entries) ...e.value]..sort((a, b) => '${b['day']}'.compareTo('${a['day']}'));
    if (all.isEmpty) return _toast('مفيش أنكر متسجل للطالب ده لسه. ضيف أنكر على يوم الأول.');
    final pick = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: const Color(0xFF1B1B1F),
      isScrollControlled: true,
      builder: (b) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(b).size.height * .7),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(12), children: [
            Text(first ? 'اختار الأنكر الأول (البداية)' : 'اختار الأنكر التاني (النهاية)', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 15)),
            for (final a in all) ListTile(dense: true, leading: Icon(switch ('${a['kind']}') { 'voice' => Icons.mic, 'photo' => Icons.image, 'video' => Icons.videocam, 'text' => Icons.notes, 'link' => Icons.link, _ => Icons.attach_file }, color: kAc, size: 18), title: Text('${a['day']}', style: const TextStyle(color: Th.cream)), subtitle: Text(ss(a['title']).isEmpty ? '${a['kind']}' : ss(a['title']), style: const TextStyle(color: kInk2, fontSize: 12)), onTap: () => Navigator.pop(b, a)),
          ]),
        ),
      ),
    );
    if (pick == null) return;
    final id = int.tryParse('${pick['id']}');
    setState(() => first ? _aa = id : _ab = id);
    _wk(first ? {'anchor_a': id} : {'anchor_b': id});
  }

  Widget _dot(Map<String, dynamic>? a, int n) => GestureDetector(
        onTap: a == null ? () => _pick(n == 1) : () => showDialog(context: context, builder: (d) => Dialog(backgroundColor: const Color(0xFF1B1B1F), child: Padding(padding: const EdgeInsets.all(12), child: Column(mainAxisSize: MainAxisSize.min, children: [Text('نقطة $n · ${a['day']}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800)), const SizedBox(height: 8), AnchorView(a: a)])))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 34, height: 34, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: a == null ? Colors.transparent : kAc, border: Border.all(color: a == null ? kInk2 : kAc, width: 2)), child: Text('$n', style: TextStyle(fontWeight: FontWeight.w900, color: a == null ? kInk2 : Colors.black))),
          const SizedBox(height: 4),
          Text(a == null ? 'اختار' : '${a['day']}', style: TextStyle(color: a == null ? kInk2 : Th.cream, fontSize: 11.5)),
        ]),
      );

  /// Two points (first / last anchor of the week) joined by a line with one small dot per day between them.
  Widget _pair() {
    final a = _anchorById(_aa), b = _anchorById(_ab);
    int between = 0;
    if (a != null && b != null) {
      final da = DateTime.tryParse('${a['day']}'), db = DateTime.tryParse('${b['day']}');
      if (da != null && db != null) between = (db.difference(da).inDays.abs() - 1).clamp(0, 14);
    }
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: kGbd)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('مقارنة الأنكر (أول الأسبوع ← آخره)', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 13)),
        const SizedBox(height: 12),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _dot(a, 1),
            Expanded(child: Padding(padding: const EdgeInsets.only(top: 16), child: Stack(alignment: Alignment.center, children: [Container(height: 2, color: kGbd), if (between > 0) Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (var i = 0; i < between; i++) Container(width: 7, height: 7, decoration: const BoxDecoration(shape: BoxShape.circle, color: kInk2))])]))),
            _dot(b, 2),
          ]),
        ),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton(onPressed: () => _pick(true), child: Text(a == null ? 'اختار النقطة 1' : 'غيّر النقطة 1', style: const TextStyle(fontSize: 12))),
          TextButton(onPressed: () => _pick(false), child: Text(b == null ? 'اختار النقطة 2' : 'غيّر النقطة 2', style: const TextStyle(fontSize: 12))),
        ]),
      ]),
    );
  }

  Future<void> _loadAnc() async {
    try {
      final m = <String, List<Map<String, dynamic>>>{};
      for (final x in await Adm.all('session_anchors?select=*&trainee_id=eq.${widget.week['trainee_id']}&order=day.desc,created_at.desc')) {
        m.putIfAbsent('${x['day']}', () => []).add(x);
      }
      if (mounted) setState(() => _anc = m);
    } catch (_) {}
  }

  Future<void> _addAnchor(_Ls l) async {
    var day = l.date.isNotEmpty ? l.date : (l.sdays.isNotEmpty ? l.sdays.first : '');
    if (day.isEmpty) {
      final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2024), lastDate: DateTime.now().add(const Duration(days: 365)));
      if (d == null) return;
      day = _k(d);
      setState(() => l.date = day);
      await _save(l, quiet: true);
    }
    if (await addAnchorFlow(context, tid: '${widget.week['trainee_id']}', day: day)) {
      await _loadAnc();
      _toast('اتحفظ ✓');
    }
  }

  List<String> _lines(String t) => t.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  /// The route (خط السير) is the same notes: whatever it says for a linked day replaces the day's text here.
  Future<void> _pullRoute() async {
    final tid = '${widget.week['trainee_id']}';
    for (final l in _ls) {
      if (l.sdays.isEmpty) continue;
      try {
        final r = await Adm.get('route_days?select=route&trainee_id=eq.$tid&day=eq.${l.sdays.first}&limit=1') as List;
        if (r.isEmpty) continue;
        final rd = RouteData.from((r.first as Map)['route']);
        if (rd.texts.isNotEmpty) l.plan.text = rd.texts.join('\n');
        if (rd.doneTexts.isNotEmpty) l.log.text = rd.doneTexts.join('\n');
      } catch (_) {}
    }
  }

  /// ...and the other way round: saving a linked day writes the same notes to the route of that day.
  Future<void> _pushRoute(_Ls l) async {
    if (l.sdays.isEmpty) return;
    final tid = '${widget.week['trainee_id']}', day = l.sdays.first;
    try {
      final r = await Adm.get('route_days?select=route&trainee_id=eq.$tid&day=eq.$day&limit=1') as List;
      final rd = RouteData.from(r.isEmpty ? null : (r.first as Map)['route']);
      final req = _lines(l.plan.text), dn = _lines(l.log.text);
      await Adm.upsert('route_days?on_conflict=trainee_id,day', {'trainee_id': tid, 'day': day, 'route': {'style': rd.style, 'items': req, 'done': dn, 'n_items': rd.nextTexts}, 'updated_at': DateTime.now().toUtc().toIso8601String()});
    } catch (_) {}
  }

  Future<void> _save(_Ls l, {bool quiet = false}) async {
    try {
      await _pushRoute(l);
      await Adm.upsert('cur_days?on_conflict=week_id,day_no', {'week_id': widget.week['id'], 'day_no': l.no, 'plan': l.plan.text.trim(), 'log': l.log.text, 'guidance': l.guidance.text, 'done': l.done, 'day_date': l.date.isEmpty ? null : l.date, 'session_days': l.sdays, 'updated_at': DateTime.now().toUtc().toIso8601String()});
      await Adm.post('cur_events', {'trainee_id': widget.week['trainee_id'], 'bucket': widget.week['bucket'], 'week_no': widget.week['week_no'], 'day_no': l.no, 'kind': l.done ? 'lesson_done' : 'day_saved'});
      _autoFinishWeek();
      if (!quiet) _toast('اتحفظ ✓');
    } catch (e) {
      _toast('$e');
    }
  }

  /// لمّا كل الجلسات المكتوبة (اللي ليها عنوان) تتعلّم خلصت، الأسبوع يتلوّن تلقائي من غير ما
  /// تحتاج تدوس على "الأسبوع خلص" بإيدك.
  void _autoFinishWeek() {
    final n = _ls.where((l) => l.plan.text.trim().isNotEmpty).length;
    final dn = _ls.where((l) => l.plan.text.trim().isNotEmpty && l.done).length;
    if (n > 0 && dn == n && !_wdone) {
      setState(() => _wdone = true);
      _wk({'done': true});
    }
  }

  Future<void> _del(_Ls l) async {
    try {
      await Adm.delete('cur_days?week_id=eq.${widget.week['id']}&day_no=eq.${l.no}');
      setState(() { _ls.remove(l); if (_ls.isEmpty) _ls.add(_Ls(1, false, '', '', '')); });
      _autoFinishWeek();
    } catch (e) {
      _toast('$e');
    }
  }

  String _k(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Every session already recorded in خط السير for this student: one entry per session, with what was done.
  Future<List<Map<String, dynamic>>> _past() async {
    final tid = '${widget.week['trainee_id']}', out = <Map<String, dynamic>>[];
    final dayRoute = <String, RouteData>{};
    try {
      final rd = await Adm.get('route_days?select=day,route&trainee_id=eq.$tid&order=day.desc&limit=120') as List;
      for (final e in rd) {
        dayRoute[ss((e as Map)['day'])] = RouteData.from(e['route']);
      }
    } catch (_) {}
    for (final t in ['daily_supply', 'archive']) {
      try {
        final r = await Adm.get('$t?select=supply_date,session_number,session_title,route&trainee_id=eq.$tid&order=supply_date.desc&limit=120') as List;
        for (final e in r) {
          final m = e as Map, rt = RouteData.from(m['route']);
          out.add({'day': ss(m['supply_date']), 'no': m['session_number'], 'title': ss(m['session_title']), 'done': rt.doneTexts, 'req': rt.texts});
        }
      } catch (_) {}
    }
    for (final k in dayRoute.keys) {
      if (!out.any((o) => o['day'] == k)) out.add({'day': k, 'no': null, 'title': '', 'done': dayRoute[k]!.doneTexts, 'req': dayRoute[k]!.texts});
    }
    out.sort((a, b) => '${b['day']}'.compareTo('${a['day']}'));
    return out;
  }

  Future<void> _addDay() async {
    final c = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B1F),
        title: const Text('الجلسة دي اتاخدت قبل كده؟', style: TextStyle(color: Th.cream, fontSize: 15)),
        content: const Text('لو اتاخدت أجيبها لك من خط السير. لو لأ، تضيفها كخطة.', style: TextStyle(color: kInk2, fontSize: 13)),
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, 'taken'), child: const Text('أيوه، اتاخدت')),
          TextButton(onPressed: () => Navigator.pop(d, 'plan'), child: const Text('لأ، أضيف جلسة (خطة)')),
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
        ],
      ),
    );
    if (c == null) return;
    final next = (_ls.isEmpty ? 0 : _ls.map((e) => e.no).reduce(math.max)) + 1;
    final blank = _ls.length == 1 && _ls.first.plan.text.trim().isEmpty && _ls.first.log.text.trim().isEmpty && _ls.first.date.isEmpty;
    if (c == 'plan') {
      final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2024), lastDate: DateTime.now().add(const Duration(days: 365)));
      if (d == null) return;
      setState(() {
        if (blank) _ls.clear();
        _ls.add(_Ls(blank ? 1 : next, false, '', '', '', date: _k(d))..open = true);
      });
      return;
    }
    final all = await _past();
    if (!mounted) return;
    if (all.isEmpty) return _toast('مفيش جلسات متسجلة في خط السير لسه.');
    final days = <String>[...{for (final x in all) '${x['day']}'}];
    final day = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1B1B1F),
      isScrollControlled: true,
      builder: (b) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(b).size.height * .75),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(14), children: [
            const Text('اختار يوم الجلسة من خط السير', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 8),
            for (final d in days)
              ListTile(
                dense: true,
                title: Text(d, style: const TextStyle(color: Th.cream)),
                subtitle: Text([for (final x in all.where((x) => x['day'] == d)) '${x['no'] == null ? '' : '#${x['no']} '}${x['title']}'.trim()].where((e) => e.isNotEmpty).join(' · '), style: const TextStyle(color: kInk2, fontSize: 12)),
                onTap: () => Navigator.pop(b, d),
              ),
          ]),
        ),
      ),
    );
    if (day == null) return;
    final ofDay = all.where((x) => x['day'] == day).toList();
    final only = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B1F),
        title: Text('كانت الجلسة الوحيدة يوم $day؟', style: const TextStyle(color: Th.cream, fontSize: 15)),
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, 'one'), child: const Text('الوحيدة')),
          TextButton(onPressed: () => Navigator.pop(d, 'more'), child: const Text('كان في جلسات تانية')),
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('سيبك، ما تسجلش حاجة')),
        ],
      ),
    );
    if (only == null) return;
    var chosen = ofDay;
    if (only == 'more' && ofDay.length > 1) {
      final sel = <int>{...List.generate(ofDay.length, (i) => i)};
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => StatefulBuilder(
          builder: (d, st) => AlertDialog(
            backgroundColor: const Color(0xFF1B1B1F),
            title: const Text('أنهي جلسات تتسجل؟', style: TextStyle(color: Th.cream, fontSize: 15)),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < ofDay.length; i++)
                CheckboxListTile(dense: true, value: sel.contains(i), onChanged: (v) => st(() => v == true ? sel.add(i) : sel.remove(i)), title: Text('${ofDay[i]['no'] == null ? 'جلسة' : '#${ofDay[i]['no']}'} ${ofDay[i]['title']}'.trim(), style: const TextStyle(color: Th.cream, fontSize: 13.5))),
            ]),
            actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('تسجيل'))],
          ),
        ),
      );
      if (ok != true || sel.isEmpty) return;
      chosen = [for (final i in sel.toList()..sort()) ofDay[i]];
    }
    final titles = [for (final x in chosen) if ('${x['title']}'.isNotEmpty) '${x['title']}'];
    final reqs = <String>[for (final x in chosen) ...List<String>.from(x['req'] as List)];
    final done = <String>[for (final x in chosen) ...List<String>.from(x['done'] as List)];
    final l = _Ls(blank ? 1 : next, false, (titles.isNotEmpty ? titles : reqs).join(' + '), done.join('\n'), '', date: day, sdays: [day])..open = true;
    setState(() {
      if (blank) _ls.clear();
      _ls.add(l);
    });
    await _save(l);
  }

  Future<void> _wk(Map<String, dynamic> b) async {
    try {
      await Adm.patch('cur_weeks?id=eq.${widget.week['id']}', b);
    } catch (e) {
      _toast('$e');
    }
  }

  Widget _f(String k, String hint, TextEditingController c) => Padding(padding: const EdgeInsets.only(top: 8), child: TextField(controller: c, minLines: 2, maxLines: 8, style: const TextStyle(color: Th.cream, fontSize: 14), decoration: InputDecoration(labelText: k, hintText: hint, filled: true, fillColor: const Color(0x0DFFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd)))));

  @override
  Widget build(BuildContext context) {
    final n = _ls.where((l) => l.plan.text.trim().isNotEmpty).length, dn = _ls.where((l) => l.plan.text.trim().isNotEmpty && l.done).length;
    return Scaffold(
      appBar: AppBar(title: Text('${bucketName(ss(widget.week['bucket']))} · أسبوع ${widget.week['week_no']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
      floatingActionButton: FloatingActionButton.extended(onPressed: _addDay, backgroundColor: kAc, foregroundColor: Colors.black, icon: const Icon(Icons.add), label: const Text('إضافة يوم')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
              Row(children: [Expanded(child: TextField(controller: _title, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(labelText: 'عنوان الأسبوع'))), IconButton(onPressed: () { _wk({'title': _title.text.trim()}); _toast('اتحفظ ✓'); }, icon: const Icon(Icons.check, color: kAc))]),
              SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: const Color(0xFF22C55E), title: const Text('شغالين عليه دلوقتي (إطار أخضر عند الطالب)', style: TextStyle(color: Th.cream, fontSize: 13.5)), value: _active, onChanged: (v) { setState(() => _active = v); _wk({'active': v}); }),
              SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: kAc, title: const Text('الأسبوع خلص (يتلوّن كله)', style: TextStyle(color: Th.cream, fontSize: 13.5)), value: _wdone, onChanged: (v) { setState(() => _wdone = v); _wk({'done': v}); }),
              _pair(),
              const SizedBox(height: 4),
              Text('الأيام: $dn / $n', style: const TextStyle(color: kInk2, fontSize: 12)),
              const SizedBox(height: 6),
              for (var i = 0; i < _ls.length; i++) _lesson(i, _ls[i]),
            ]),
    );
  }

  Widget _lesson(int i, _Ls l) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: l.done ? const Color(0xFF22C55E) : kGbd)),
        child: Column(children: [
          Row(children: [
            Checkbox(value: l.done, activeColor: const Color(0xFF22C55E), onChanged: (v) { setState(() => l.done = v ?? false); if (l.plan.text.trim().isNotEmpty) _save(l, quiet: true); }),
            Expanded(child: TextField(controller: l.plan, style: const TextStyle(color: Th.cream, fontSize: 14), onSubmitted: (_) => _save(l), decoration: InputDecoration(isDense: true, border: InputBorder.none, hintText: 'المطلوب في اليوم ${i + 1}', hintStyle: const TextStyle(color: kInk2)))),
            IconButton(onPressed: () => _save(l), icon: const Icon(Icons.check, color: kAc, size: 20)),
            IconButton(onPressed: () => setState(() => l.open = !l.open), icon: Icon(l.open ? Icons.expand_less : Icons.expand_more, color: kInk2, size: 20)),
            IconButton(onPressed: () => _del(l), icon: const Icon(Icons.close, color: kInk2, size: 18)),
          ]),
          if (l.date.isNotEmpty || l.sdays.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 4), child: Align(alignment: Alignment.centerRight, child: Text('📅 ${l.date}${l.sdays.isEmpty ? '' : ' · من خط السير: ${l.sdays.join('، ')}'}', style: const TextStyle(color: kInk2, fontSize: 11.5)))),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final a in (_anc[l.date.isNotEmpty ? l.date : (l.sdays.isNotEmpty ? l.sdays.first : '-')] ?? const <Map<String, dynamic>>[])) AnchorView(a: a),
              Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () => _addAnchor(l), icon: const Icon(Icons.add, size: 16), label: const Text('أنكر', style: TextStyle(fontSize: 12)))),
            ]),
          ),
          if (l.open) Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: Column(children: [_f('اللي تم الانتهاء منه', 'اللي اتعمل فعلًا…', l.log), _f('Hint / Guidance (ليك)', 'توجيه للمدرب…', l.guidance)])),
        ]),
      );
}
