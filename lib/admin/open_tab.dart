import 'dart:ui' show FontFeature;
import 'dart:async';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'session_review.dart';
import 'ui.dart';
import 'links_panel.dart';

/// Dashboard > Open: sessions running now (live timer) and finished ones still waiting to be reviewed.
class OpenTab extends StatefulWidget {
  final ValueChanged<int>? onCount;
  const OpenTab({super.key, this.onCount});
  @override
  State<OpenTab> createState() => _OpenTabState();
}

class _OpenTabState extends State<OpenTab> {
  List<Map<String, dynamic>> _run = [], _pend = [];
  Map<String, String> _names = {};
  bool _loaded = false;
  String _err = '';
  Timer? _tick, _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _run.any((x) => x['paused_at'] == null)) setState(() {});
    });
    _poll = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  @override
  void dispose() {
    _tick?.cancel();
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        Adm.get('session_live?select=*&status=eq.running'),
        Adm.get('session_live?select=*&status=eq.pending&order=day.asc'),
        if (_names.isEmpty) Adm.get('basic_info?select=id,trainee'),
      ]);
      if (_names.isEmpty && r.length > 2) _names = {for (final x in (r[2] as List)) '${(x as Map)['id']}': ss(x['trainee'])};
      if (!mounted) return;
      setState(() {
        _run = (r[0] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _pend = (r[1] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _loaded = true;
        _err = '';
      });
      widget.onCount?.call(_run.length + _pend.length);
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  String _elapsed(Map x) {
    final st = DateTime.tryParse('${x['day']}T${x['start_time']}');
    if (st == null) return '--:--:--';
    final el = (DateTime.now().difference(st).inSeconds - SessionOps.pausedSecs(x)).clamp(0, 99999999);
    String p(int n) => n.toString().padLeft(2, '0');
    return '${p(el ~/ 3600)}:${p((el % 3600) ~/ 60)}:${p(el % 60)}';
  }

  String _t5(dynamic v) => ss(v).length >= 5 ? ss(v).substring(0, 5) : ss(v);

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// Manual Punch in: pick an active trainee who has nothing running/recorded today, then confirm.
  /// This is the only way to start a session now — no one-tap shortcut from anywhere else.
  Future<void> _manualPunchIn() async {
    List<Map<String, dynamic>> opts = [];
    String err = '';
    try {
      final today = () { final n = DateTime.now(); return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}'; }();
      final r = await Future.wait([
        Adm.get('basic_info?select=id,trainee,status_as_of_today&limit=1000'),
        Adm.get('session_live?day=eq.$today&status=in.(running,pending,done)&select=trainee_id'),
        Adm.get('daily_supply?supply_date=eq.$today&select=trainee_id'),
      ]);
      final busy = {
        for (final x in (r[1] as List)) ss((x as Map)['trainee_id']),
        for (final x in (r[2] as List)) ss((x as Map)['trainee_id']),
      };
      opts = (r[0] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .where((x) => RegExp(r'^active', caseSensitive: false).hasMatch(ss(x['status_as_of_today']).trim()) && !busy.contains(ss(x['id'])) && ss(x['trainee']).toLowerCase().trim() != 'thabit mock')
          .toList()
        ..sort((a, b) => ss(a['trainee']).compareTo(ss(b['trainee'])));
    } catch (e) {
      err = '$e';
    }
    if (!mounted) return;
    String q = '';
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141416),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(builder: (c, setS) {
        final filtered = opts.where((x) => ss(x['trainee']).toLowerCase().contains(q.toLowerCase())).toList();
        return Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.of(c).viewInsets.bottom),
          child: SizedBox(
            height: MediaQuery.of(c).size.height * 0.7,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Punch in يدوي — اختار الطالب', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 10),
              TextField(style: const TextStyle(color: Th.cream), decoration: InputDecoration(isDense: true, hintText: 'دوّر بالاسم', hintStyle: const TextStyle(color: kInk2), filled: true, fillColor: const Color(0x14FFFFFF), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd))), onChanged: (v) => setS(() => q = v)),
              const SizedBox(height: 10),
              if (err.isNotEmpty) Text('❌ $err', style: const TextStyle(color: Color(0xFFFF8A8A))),
              if (err.isEmpty && filtered.isEmpty) const Padding(padding: EdgeInsets.only(top: 10), child: Hint('مفيش حد متاح (يا إما كله عنده جلسة النهارده، يا إما مش active).')),
              Expanded(
                child: ListView(children: [
                  for (final x in filtered)
                    ListTile(
                      title: Text(ss(x['trainee']), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700)),
                      trailing: const Icon(Icons.chevron_left, color: kInk2),
                      onTap: () => Navigator.pop(c, x),
                    ),
                ]),
              ),
            ]),
          ),
        );
      }),
    );
    if (picked == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF17171A),
        title: Text('Punch in لـ ${ss(picked['trainee'])} دلوقتي؟', style: const TextStyle(color: Th.cream, fontSize: 16)),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('لأ')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('يالّا بينا'))],
      ),
    );
    if (ok != true) return;
    try {
      await SessionOps.punchIn(ss(picked['id']));
      await _load();
      _snack('تم Punch in لـ ${ss(picked['trainee'])} ✓');
    } catch (e) {
      _snack('ما اتعملش: $e');
    }
  }

  Future<void> _review(Map<String, dynamic> x) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SessionReviewPage(id: '${x['id']}', name: _names['${x['trainee_id']}'] ?? '—')));
    _load();
  }

  Future<void> _out(Map<String, dynamic> x) async {
    try {
      await SessionOps.punchOut(x);
      final end = hms(DateTime.now());
      if (mounted) await _editTimes(x, _t5(x['start_time']), _t5(end));
      await _load();
      final r = _pend.where((e) => '${e['id']}' == '${x['id']}');
      if (r.isNotEmpty && mounted) await _review(r.first);
    } catch (e) {
      _snack('ما اتحفظش: $e');
    }
  }

  /// Right after Punch out: keep the times or fix them (e.g. punched in/out late or early).
  Future<void> _editTimes(Map<String, dynamic> x, String st0, String en0) async {
    var st = st0, en = en0;
    String err = '';
    TimeOfDay tod(String v) => TimeOfDay(hour: int.tryParse(v.split(':')[0]) ?? 0, minute: int.tryParse(v.split(':')[1]) ?? 0);
    String fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dctx) => StatefulBuilder(builder: (c, setS) {
        Widget row(String l, String v, void Function(String) f) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(child: Text(l, style: const TextStyle(color: kInk2))),
                GestureDetector(
                  onTap: () async {
                    final t = await showTimePicker(context: c, initialTime: tod(v));
                    if (t != null) setS(() => f(fmt(t)));
                  },
                  child: Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kGbd)), child: Text(v, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16))),
                ),
              ]),
            );
        final m = minsBetween(st, en);
        return AlertDialog(
          backgroundColor: const Color(0xFF17171A),
          title: const Text('السيشن خلصت. تعدّل الوقت؟', style: TextStyle(color: Th.cream, fontSize: 16, fontWeight: FontWeight.w800)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            row('البداية', st, (v) => st = v),
            row('النهاية', en, (v) => en = v),
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(m > 0 ? 'المدة: ${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}' : 'النهاية لازم تكون بعد البداية', style: TextStyle(color: m > 0 ? kInk2 : const Color(0xFFF87171), fontSize: 12.5))),
            if (err.isNotEmpty) Text(err, style: const TextStyle(color: Color(0xFFF87171), fontSize: 12)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('سيبها زي ما هي')),
            FilledButton(
              onPressed: m <= 0
                  ? null
                  : () async {
                      if (st == st0 && en == en0) return Navigator.pop(dctx);
                      try {
                        await SessionOps.setTimes(x, st, en);
                        x['start_time'] = '$st:00';
                        if (dctx.mounted) Navigator.pop(dctx);
                      } catch (e) {
                        setS(() => err = '$e');
                      }
                    },
              child: const Text('احفظ'),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _pauseToggle(Map<String, dynamic> x) async {
    try {
      if (x['paused_at'] != null) {
        await SessionOps.resume(x);
      } else {
        await SessionOps.pause(x);
      }
      await _load();
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _cont(Map<String, dynamic> x) async {
    try {
      await SessionOps.extend(x);
      await _load();
    } catch (e) {
      _snack('ما اتحفظش: $e');
    }
  }

  Future<void> _drop(Map<String, dynamic> x) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        title: const Text('تمسح الجلسة دي خالص؟', style: TextStyle(color: Th.cream)),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('امسح', style: TextStyle(color: Color(0xFFEF4444))))],
      ),
    );
    if (ok != true) return;
    try {
      await SessionOps.drop(x['id']);
      await _load();
    } catch (e) {
      _snack('$e');
    }
  }

  Widget _item(Map<String, dynamic> x, bool run) {
    final late = !run && DateTime.now().difference(DateTime.tryParse(ss(x['updated_at'] ?? x['created_at'])) ?? DateTime.now()).inHours > 24;
    final name = _names['${x['trainee_id']}'] ?? '—';
    final color = run ? kAc : (late ? const Color(0xFFF59E0B) : const Color(0xFF374151));
    Widget btn(String t, VoidCallback f, {bool ac = false, bool danger = false}) => GestureDetector(
          onTap: f,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: ac ? kAc : Colors.transparent, borderRadius: BorderRadius.circular(12), border: ac ? null : Border.all(color: kGbd)),
            child: Text(t, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: ac ? const Color(0xFF04231A) : (danger ? const Color(0xFFEF4444) : Th.cream))),
          ),
        );
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: color)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${run ? '⏱ ' : ''}$name · #${x['session_number'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, color: Th.cream)),
        Text('${x['day']} · ${_t5(x['start_time'])}${x['end_time'] != null ? ' – ${_t5(x['end_time'])}' : ''}${x['auto_closed'] == true ? ' · اتقفلت تلقائي' : ''}', style: const TextStyle(color: kInk2, fontSize: 12.5)),
        const SizedBox(height: 6),
        if (run) Text('${x['paused_at'] != null ? '⏸ ' : ''}${_elapsed(x)}', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: x['paused_at'] != null ? const Color(0xFFF59E0B) : kAc, fontFeatures: [FontFeature.tabularFigures()])) else const Hint('خلصت بس لسه ما اتقفلتش: راجع واعتمد، أو امسح.'),
        const SizedBox(height: 6),
        if (run && x['ask_at'] != null) ...[
          Text('عدّى ${x['ask_after_min']} دقيقة. متأكد إنك عايز تكمل؟', style: const TextStyle(fontWeight: FontWeight.w800, color: Th.cream)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [btn('أكمّل ساعة كمان', () => _cont(x), ac: true), btn('اقفل دلوقتي', () => _out(x))]),
        ] else
          Wrap(spacing: 8, runSpacing: 6, children: run ? [btn(x['paused_at'] != null ? '▶ كمّل' : '⏸ Pause', () => _pauseToggle(x)), btn('Punch out', () => _out(x), ac: true)] : [btn('راجع', () => _review(x), ac: true), btn('امسح', () => _drop(x), danger: true)]),
      ]),
    );
  }

  int _sub = 0; // 0 = sessions, 1 = links

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(children: [
            Pill('الجلسات', _sub == 0, () => setState(() => _sub = 0)),
            const SizedBox(width: 8),
            Pill('Links', _sub == 1, () => setState(() => _sub = 1)),
          ]),
        ),
        Expanded(child: _sub == 0 ? _sessionsBody(context) : const LinksPanel()),
      ]);

  Widget _sessionsBody(BuildContext context) {
    final all = [..._run.map((e) => (e, true)), ..._pend.map((e) => (e, false))];
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 30), children: [
        Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: _manualPunchIn, icon: const Icon(Icons.play_arrow, size: 18), label: const Text('Punch in يدوي'))),
        const SizedBox(height: 10),
        if (_err.isNotEmpty) Text('❌ $_err', style: const TextStyle(color: Color(0xFFFF8A8A))),
        if (!_loaded && _err.isEmpty) const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator(color: Th.cream))),
        if (_loaded && all.isEmpty) const Padding(padding: EdgeInsets.only(top: 14), child: Hint('There are no open sessions. Everything is closed ✅')),
        for (final e in all) _item(e.$1, e.$2),
      ]),
    );
  }
}
