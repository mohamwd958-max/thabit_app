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
      final out = <Map<String, dynamic>>[];
      for (final t in ['daily_supply', 'archive']) {
        final r = await Adm.get('$t?select=id,supply_date,session_number,session_title,route&trainee_id=eq.${widget.tid}&order=supply_date.desc&limit=40');
        for (final e in (r as List? ?? [])) {
          out.add({...Map<String, dynamic>.from(e as Map), '_t': t});
        }
      }
      out.sort((a, b) => ss(b['supply_date']).compareTo(ss(a['supply_date'])));
      if (mounted) setState(() { _rows = out; _load = false; });
    } catch (e) {
      if (mounted) setState(() { _msg = '❌ $e'; _load = false; });
    }
  }

  Future<void> _edit(Map<String, dynamic> r) async {
    final d = RouteData.from(r['route']);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141416),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.of(c).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('جلسة ${ss(r['session_number'])} · ${ss(r['supply_date'])}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 10),
            RouteEditor(data: d),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: FilledButton(onPressed: () => Navigator.pop(c, true), style: FilledButton.styleFrom(backgroundColor: kAc, foregroundColor: const Color(0xFF04231A)), child: const Text('حفظ'))),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: () { for (final x in d.items) { x.clear(); } for (final x in d.done) { x.clear(); } Navigator.pop(c, true); }, child: const Text('مسح خط السير', style: TextStyle(color: Color(0xFFEF4444)))),
            ]),
          ]),
        ),
      ),
    );
    if (saved != true) return;
    try {
      await Adm.patch('${r['_t']}?id=eq.${r['id']}', {'route': d.toJson()});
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
                if (_rows.isEmpty) const Hint('مفيش جلسات متسجّلة للطالب ده.'),
                for (final r in _rows)
                  GestureDetector(
                    onTap: () => _edit(r),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd), color: const Color(0x0DFFFFFF)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Text('جلسة ${ss(r['session_number'])}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
                          const SizedBox(width: 10),
                          Text(ss(r['supply_date']), style: const TextStyle(color: kInk2, fontSize: 12)),
                          const Spacer(),
                          Text(r['route'] == null ? '+ أضف' : 'تعديل', style: const TextStyle(color: kAc, fontSize: 12, fontWeight: FontWeight.w700)),
                        ]),
                        if (ss(r['session_title']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(ss(r['session_title']), style: const TextStyle(color: kInk2, fontSize: 13))),
                        if (r['route'] is Map) ...[
                          for (final t in (RouteData.from(r['route']).doneTexts)) Text('✅ $t', style: const TextStyle(color: Th.cream, fontSize: 12.5)),
                          for (final t in (RouteData.from(r['route']).texts)) Text('🎯 $t', style: const TextStyle(color: Th.cream, fontSize: 12.5)),
                        ],
                      ]),
                    ),
                  ),
              ]),
      );
}
