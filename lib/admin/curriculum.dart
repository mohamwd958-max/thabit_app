import 'route_page.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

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

/// Cells the baseline (our first assessment, out of 10) takes from the battery.
int baseCells(double? score, int cap) => score == null ? 0 : (score / 10 * cap).round().clamp(score > 0 ? 1 : 0, cap);

class Battery extends StatelessWidget {
  final int weeks, cap;
  final double? baseline; // 0..10, dimmed merged block, not our work
  final VoidCallback? onBase;
  final void Function(int idx)? onTap;
  const Battery({super.key, required this.weeks, required this.cap, this.baseline, this.onBase, this.onTap});
  @override
  Widget build(BuildContext context) {
    final bc = baseCells(baseline, cap), n = cap < bc + weeks + 2 ? bc + weeks + 2 : cap;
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
                      child: bc >= 2 ? FittedBox(fit: BoxFit.scaleDown, child: Text('$bs/10', style: const TextStyle(color: Color(0xFFE6E2D9), fontSize: 10, fontWeight: FontWeight.w800, decoration: TextDecoration.none))) : null,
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

Future<void> showBaseline(BuildContext context, String bucket, Map? b) => showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B1F),
        title: Text('${bucketName(bucket)} — مستوى البداية ${ss(b?['score'])}/10', style: const TextStyle(color: Th.cream, fontSize: 15)),
        content: Text(ss(b?['judgment']).isEmpty ? 'مفيش تفسير متسجّل للتقييم ده.' : ss(b?['judgment']), style: const TextStyle(color: kInk2, height: 1.6)),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('تمام'))],
      ),
    );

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
      if (mounted) setState(() { _w = m; _bl = {for (final x in bl) ss((x as Map)['bucket']): Map<String, dynamic>.from(x)}; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _card((String, String, String, String) b) {
    final n = (_w[b.$1] ?? []).length, cap = _days >= 5 ? 12 : 20;
    return GestureDetector(
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => BucketPage(row: widget.row, bucket: b.$1, days: _days)));
        _load();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
        decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Directionality(textDirection: TextDirection.rtl, child: Row(children: [Expanded(child: Text(b.$2, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 13.5))), Text(n == 0 ? 'لسه' : '$n أسبوع', style: const TextStyle(color: kInk2, fontSize: 11.5))])),
          const SizedBox(height: 8),
          Battery(weeks: n, cap: cap, baseline: double.tryParse(ss(_bl[b.$1]?['score'])), onBase: () => showBaseline(context, b.$1, _bl[b.$1])),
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
      Hint('كل خانة = أسبوع. ${_days >= 5 ? '' : 'الطالب ده $_days أيام في الأسبوع فالبطارية أطول. '}اضغط على bucket عشان تفتحه.'),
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
    final sc = TextEditingController(text: ss(_bl?['score'])), jd = TextEditingController(text: ss(_bl?['judgment']));
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B1F),
        title: Text('مستوى البداية — ${bucketName(widget.bucket)}', style: const TextStyle(color: Th.cream, fontSize: 15)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: sc, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: const TextStyle(color: Th.cream), decoration: const InputDecoration(labelText: 'الدرجة من 10 (مثلًا 2.5)')),
          const SizedBox(height: 8),
          TextField(controller: jd, minLines: 3, maxLines: 8, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(labelText: 'ليه حكمنا كده (الطالب هيشوفه)')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('حفظ'))],
      ),
    );
    if (ok != true) return;
    final v = double.tryParse(sc.text.trim().replaceAll(',', '.'));
    if (v == null || v < 0 || v > 10) return _toast('الدرجة لازم تكون من 0 لـ 10.');
    try {
      await Adm.upsert('cur_baseline?on_conflict=trainee_id,bucket', {'trainee_id': _id, 'bucket': widget.bucket, 'score': v, 'judgment': jd.text.trim(), 'updated_at': DateTime.now().toUtc().toIso8601String()});
      await Adm.post('cur_events', {'trainee_id': _id, 'bucket': widget.bucket, 'kind': 'baseline_set', 'payload': {'score': v}});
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
        Battery(weeks: _w.length, cap: widget.days >= 5 ? 12 : 20, baseline: double.tryParse(ss(_bl?['score'])), onBase: () => showBaseline(context, widget.bucket, _bl), onTap: (i) async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => WeekPage(row: widget.row, week: _w[i], days: widget.days)));
          _load();
        }),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: _editBase, icon: const Icon(Icons.fact_check_outlined, size: 18), label: Text(_bl == null ? 'سجّل مستوى البداية (اختبار)' : 'مستوى البداية: ${ss(_bl!['score'])}/10 — تعديل')),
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
              decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14), border: Border(right: BorderSide(color: heatOf(baseCells(double.tryParse(ss(_bl?['score'])), widget.days >= 5 ? 12 : 20) + i), width: 4), top: const BorderSide(color: kGbd), bottom: const BorderSide(color: kGbd), left: const BorderSide(color: kGbd))),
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
  final TextEditingController plan, log, guidance;
  _Ls(this.no, this.done, String p, String l, String g)
      : plan = TextEditingController(text: p),
        log = TextEditingController(text: l),
        guidance = TextEditingController(text: g);
}

class _WeekPageState extends State<WeekPage> {
  final List<_Ls> _ls = [];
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
      _ls.add(_Ls(num.tryParse(ss(m['day_no']))?.toInt() ?? _ls.length + 1, m['done'] == true, ss(m['plan']), ss(m['log']), ss(m['guidance'])));
    }
    if (_ls.isEmpty) _ls.add(_Ls(1, false, '', '', ''));
    if (mounted) setState(() => _loading = false);
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _save(_Ls l, {bool quiet = false}) async {
    try {
      await Adm.upsert('cur_days?on_conflict=week_id,day_no', {'week_id': widget.week['id'], 'day_no': l.no, 'plan': l.plan.text.trim(), 'log': l.log.text, 'guidance': l.guidance.text, 'done': l.done, 'updated_at': DateTime.now().toUtc().toIso8601String()});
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
      floatingActionButton: FloatingActionButton.extended(onPressed: () => setState(() { _ls.add(_Ls((_ls.isEmpty ? 0 : _ls.map((e) => e.no).reduce(math.max)) + 1, false, '', '', '')..open = true); }), backgroundColor: kAc, foregroundColor: Colors.black, icon: const Icon(Icons.add), label: const Text('جلسة')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
              Row(children: [Expanded(child: TextField(controller: _title, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(labelText: 'عنوان الأسبوع'))), IconButton(onPressed: () { _wk({'title': _title.text.trim()}); _toast('اتحفظ ✓'); }, icon: const Icon(Icons.check, color: kAc))]),
              SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: const Color(0xFF22C55E), title: const Text('شغالين عليه دلوقتي (إطار أخضر عند الطالب)', style: TextStyle(color: Th.cream, fontSize: 13.5)), value: _active, onChanged: (v) { setState(() => _active = v); _wk({'active': v}); }),
              SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: kAc, title: const Text('الأسبوع خلص (يتلوّن كله)', style: TextStyle(color: Th.cream, fontSize: 13.5)), value: _wdone, onChanged: (v) { setState(() => _wdone = v); _wk({'done': v}); }),
              const SizedBox(height: 4),
              Text('الجلسات: $dn / $n', style: const TextStyle(color: kInk2, fontSize: 12)),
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
            Expanded(child: TextField(controller: l.plan, style: const TextStyle(color: Th.cream, fontSize: 14), onSubmitted: (_) => _save(l), decoration: InputDecoration(isDense: true, border: InputBorder.none, hintText: 'الدرس ${i + 1} (اكتب اسمه)', hintStyle: const TextStyle(color: kInk2)))),
            IconButton(onPressed: () => _save(l), icon: const Icon(Icons.check, color: kAc, size: 20)),
            IconButton(onPressed: () => setState(() => l.open = !l.open), icon: Icon(l.open ? Icons.expand_less : Icons.expand_more, color: kInk2, size: 20)),
            IconButton(onPressed: () => _del(l), icon: const Icon(Icons.close, color: kInk2, size: 18)),
          ]),
          if (l.open) Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: Column(children: [_f('اللي حصل (ليك)', 'اللي اتعمل فعلًا…', l.log), _f('Hint / Guidance (ليك)', 'توجيه للمدرب…', l.guidance)])),
        ]),
      );
}
