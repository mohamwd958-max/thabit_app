import 'dart:ui' show FontFeature;
import 'dart:async';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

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
      if (mounted && _run.isNotEmpty) setState(() {});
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
    final el = DateTime.now().difference(st).inSeconds.clamp(0, 99999999);
    String p(int n) => n.toString().padLeft(2, '0');
    return '${p(el ~/ 3600)}:${p((el % 3600) ~/ 60)}:${p(el % 60)}';
  }

  String _t5(dynamic v) => ss(v).length >= 5 ? ss(v).substring(0, 5) : ss(v);

  void _soon() => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الإجراء ده بيتنقل في الخطوة الجاية.')));

  Widget _item(Map<String, dynamic> x, bool run) {
    final late = !run && DateTime.now().difference(DateTime.tryParse(ss(x['updated_at'] ?? x['created_at'])) ?? DateTime.now()).inHours > 24;
    final name = _names['${x['trainee_id']}'] ?? '—';
    final color = run ? kAc : (late ? const Color(0xFFF59E0B) : const Color(0xFF374151));
    Widget btn(String t, {bool ac = false, bool danger = false}) => GestureDetector(
          onTap: _soon,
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
        if (run) Text(_elapsed(x), textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: kAc, fontFeatures: [FontFeature.tabularFigures()])) else const Hint('خلصت بس لسه ما اتقفلتش: راجع واعتمد، أو امسح.'),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 6, children: run ? [btn('↩ للجلسة'), btn('Punch out', ac: true)] : [btn('راجع', ac: true), btn('امسح', danger: true)]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = [..._run.map((e) => (e, true)), ..._pend.map((e) => (e, false))];
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 30), children: [
        if (_err.isNotEmpty) Text('❌ $_err', style: const TextStyle(color: Color(0xFFFF8A8A))),
        if (!_loaded && _err.isEmpty) const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator(color: Th.cream))),
        if (_loaded && all.isEmpty) const Padding(padding: EdgeInsets.only(top: 14), child: Hint('مفيش حاجة مفتوحة. كل الجلسات اتقفلت ✅')),
        for (final e in all) _item(e.$1, e.$2),
      ]),
    );
  }
}
