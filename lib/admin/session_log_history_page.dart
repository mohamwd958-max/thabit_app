import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

/// Every session ever recorded for this trainee (any day, even last month/last year), with its
/// private Log cells editable right here — not just the most recent/open one.
class SessionLogHistoryPage extends StatefulWidget {
  final String tid, name;
  const SessionLogHistoryPage({super.key, required this.tid, required this.name});
  @override
  State<SessionLogHistoryPage> createState() => _SessionLogHistoryPageState();
}

class _SessionLogHistoryPageState extends State<SessionLogHistoryPage> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String _open = '';
  final Map<String, List<TextEditingController>> _cells = {};
  final Map<String, bool> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Adm.get('session_live?trainee_id=eq.${widget.tid}&select=id,day,session_number,title,sub_title,status,summary&order=day.desc,session_number.desc&limit=500') as List;
      if (mounted) setState(() { _rows = r.map((e) => Map<String, dynamic>.from(e as Map)).toList(); _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _loading = false; });
    }
  }

  List<TextEditingController> _ctrls(Map<String, dynamic> r) {
    final id = ss(r['id']);
    return _cells.putIfAbsent(id, () {
      final sm = r['summary'] is Map ? Map<String, dynamic>.from(r['summary'] as Map) : <String, dynamic>{};
      final cells = (sm['cells'] as List?) ?? [];
      final l = cells.map((c) => TextEditingController(text: ss(c))).toList();
      return l.isEmpty ? [TextEditingController()] : l;
    });
  }

  Future<void> _save(Map<String, dynamic> r) async {
    final id = ss(r['id']);
    setState(() => _busy[id] = true);
    try {
      final sm = r['summary'] is Map ? Map<String, dynamic>.from(r['summary'] as Map) : <String, dynamic>{};
      final fin = _ctrls(r).map((c) => c.text.trim()).where((c) => c.isNotEmpty).toList();
      await Adm.patch('session_live?id=eq.$id', {'summary': {...sm, 'cells': fin}, 'updated_at': DateTime.now().toUtc().toIso8601String()});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتحفظ ✓')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => _busy[id] = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Th.cream, title: Text('سجل الجلسات (Log) · ${widget.name}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: Th.cream))
            : RefreshIndicator(
                color: Th.onInk,
                backgroundColor: Th.cream,
                onRefresh: _load,
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  const Hint('أي جلسة من أي وقت — عدّل في الـ Log الخاص بيك واحفظ. ده ما بيوصلش للطالب.'),
                  const SizedBox(height: 8),
                  if (_rows.isEmpty) const Hint('مفيش جلسات متسجّلة لسه.'),
                  for (final r in _rows) _item(r),
                ]),
              ),
      );

  Widget _item(Map<String, dynamic> r) {
    final id = ss(r['id']), open = _open == id, busy = _busy[id] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(border: Border.all(color: kGbd), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(
          onTap: () => setState(() => _open = open ? '' : id),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(child: Text('جلسة ${ss(r['session_number'])} · ${ss(r['day'])}${ss(r['title']).isEmpty ? '' : ' — ${ss(r['title'])}'}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800))),
              Icon(open ? Icons.expand_less : Icons.expand_more, color: kInk2),
            ]),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Divider(color: kGbd),
              const Text('📒 الـ Log', style: TextStyle(color: kInk2, fontSize: 12)),
              for (var k = 0; k < _ctrls(r).length; k++)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(children: [
                    Expanded(child: TextField(controller: _ctrls(r)[k], style: const TextStyle(color: Th.cream), decoration: InputDecoration(isDense: true, filled: true, fillColor: const Color(0x14FFFFFF), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kGbd))))),
                    IconButton(onPressed: () => setState(() => _ctrls(r).length > 1 ? _ctrls(r).removeAt(k) : _ctrls(r)[0].clear()), icon: const Icon(Icons.close, color: kInk2, size: 18)),
                  ]),
                ),
              Row(children: [
                TextButton(onPressed: () => setState(() => _ctrls(r).add(TextEditingController())), child: const Text('+ ضيف خلية')),
                const Spacer(),
                FilledButton(onPressed: busy ? null : () => _save(r), child: Text(busy ? '...' : 'احفظ')),
              ]),
            ]),
          ),
      ]),
    );
  }
}
