import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'route_editor.dart';
import 'ui.dart';

/// Edit a student's "خط السير" (what we did / what is asked) for any session, any time, without opening a session.
class RoutePage extends StatefulWidget {
  final String tid, name;
  const RoutePage({super.key, required this.tid, required this.name});
  @override
  State<RoutePage> createState() => _RoutePageState();
}

class _RoutePageState extends State<RoutePage> {
  List<Map<String, dynamic>> _rows = [];
  bool _load = true;
  String _msg = '';

  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    try {
      final byDay = <String, Map<String, dynamic>>{};
      for (final t in ['daily_supply', 'archive']) {
        final r = await Adm.get('$t?select=id,supply_date,session_number,session_title,route&trainee_id=eq.${widget.tid}&order=supply_date.desc&limit=40');
        for (final e in (r as List? ?? [])) {
          final m = Map<String, dynamic>.from(e as Map);
          byDay.putIfAbsent(ss(m['supply_date']), () => {'day': ss(m['supply_date'])}).addAll({'ses': {...m, '_t': t}});
        }
      }
      final rd = await Adm.get('route_days?select=day,route&trainee_id=eq.${widget.tid}&order=day.desc&limit=60');
      for (final e in (rd as List? ?? [])) {
        final m = Map<String, dynamic>.from(e as Map);
        byDay.putIfAbsent(ss(m['day']), () => {'day': ss(m['day'])})['dayRoute'] = m['route'];
      }
      final out = byDay.values.toList()..sort((a, b) => ss(b['day']).compareTo(ss(a['day'])));
      if (mounted) setState(() { _rows = out; _load = false; });
    } catch (e) {
      if (mounted) setState(() { _msg = '❌ $e'; _load = false; });
    }
  }

  Future<void> _addDay() async {
    final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2024), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (d == null) return;
    final k = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final ex = _rows.where((r) => r['day'] == k);
    _edit(ex.isNotEmpty ? ex.first : {'day': k});
  }

  Future<void> _edit(Map<String, dynamic> r) async {
    final d = RouteData.from(r['dayRoute']);
    final ses = r['ses'] as Map<String, dynamic>?;
    final sd = RouteData.from(ses?['route']);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141416),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SizedBox(
        height: MediaQuery.of(c).size.height * 0.88,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ss(r['day']), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 10),
            Expanded(
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  RouteEditor(data: d, doneLabel: '✅ اللي عملناه في اليوم', itemsLabel: '🎯 المطلوب في اليوم', nextLabel: '➡ بعد كده (اليوم)'),
                  if (ses != null) ...[
                    const Divider(color: kGbd, height: 28),
                    Text('جلسة ${ss(ses['session_number'])} (النص التاني من الخلية)', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 13)),
                    RouteEditor(data: sd, compact: true, doneLabel: '✅ اللي عملناه في الجلسة', itemsLabel: '🎯 المطلوب من الجلسة', nextLabel: '➡ بعد كده (الجلسة)'),
                  ],
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: FilledButton(onPressed: () => Navigator.pop(c, true), style: FilledButton.styleFrom(backgroundColor: kAc, foregroundColor: const Color(0xFF04231A)), child: const Text('حفظ'))),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: () { for (final x in [...d.items, ...d.done, ...sd.items, ...sd.done]) { x.clear(); } Navigator.pop(c, true); }, child: const Text('مسح الكل', style: TextStyle(color: Color(0xFFEF4444)))),
            ]),
          ]),
        ),
      ),
    );
    if (saved != true) return;
    try {
      sd.style = d.style;
      await Adm.upsert('route_days?on_conflict=trainee_id,day', {'trainee_id': widget.tid, 'day': r['day'], 'route': d.toJson(), 'updated_at': DateTime.now().toUtc().toIso8601String()});
      if (ses != null) await Adm.patch('${ses['_t']}?id=eq.${ses['id']}', {'route': sd.toJson()});
      await _go();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Th.cream, title: Text('خط السير · ${widget.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
        body: _load
            ? const Center(child: CircularProgressIndicator(color: Th.cream))
            : ListView(padding: const EdgeInsets.all(16), children: [
                if (_msg.isNotEmpty) Text(_msg, style: const TextStyle(color: Color(0xFFFF8A8A))),
                Align(alignment: Alignment.centerRight, child: OutlinedButton(onPressed: _addDay, child: const Text('+ يوم جديد (من غير جلسة)'))),
                if (_rows.isEmpty) const Hint('مفيش أيام متسجّلة للطالب ده.'),
                for (final r in _rows)
                  GestureDetector(
                    onTap: () => _edit(r),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd), color: const Color(0x0DFFFFFF)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Text(ss(r['day']), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
                          if (r['ses'] != null) Padding(padding: const EdgeInsets.only(right: 10, left: 10), child: Text('جلسة ${ss((r['ses'] as Map)['session_number'])}', style: const TextStyle(color: kInk2, fontSize: 12))),
                          const Spacer(),
                          const Text('تعديل', style: TextStyle(color: kAc, fontSize: 12, fontWeight: FontWeight.w700)),
                        ]),
                        for (final t in RouteData.from(r['dayRoute']).doneTexts) Text('✅ $t', style: const TextStyle(color: Th.cream, fontSize: 12.5)),
                        for (final t in RouteData.from(r['dayRoute']).texts) Text('🎯 $t', style: const TextStyle(color: Th.cream, fontSize: 12.5)),
                        for (final t in RouteData.from(r['dayRoute']).nextTexts) Text('➡ $t', style: const TextStyle(color: Th.cream, fontSize: 12.5)),
                        if (r['ses'] != null && (r['ses'] as Map)['route'] != null) ...[
                          for (final t in RouteData.from((r['ses'] as Map)['route']).doneTexts) Text('   ↳ ✅ $t', style: const TextStyle(color: kInk2, fontSize: 12)),
                          for (final t in RouteData.from((r['ses'] as Map)['route']).texts) Text('   ↳ 🎯 $t', style: const TextStyle(color: kInk2, fontSize: 12)),
                        ],
                      ]),
                    ),
                  ),
              ]),
      );
}
