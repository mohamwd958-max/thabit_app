import 'dart:async';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

/// Dev log: free board of cells (notes / to-dos), same `dev_log` table the website's Development log
/// uses. Native, lighter version (no voice/image here) — lives as a tab next to Notes.
class DevLogPage extends StatefulWidget {
  const DevLogPage({super.key});
  @override
  State<DevLogPage> createState() => _DevLogPageState();
}

const _colors = <Color?>[null, Color(0xFFfef3c7), Color(0xFFd1fae5), Color(0xFFdbeafe), Color(0xFFfce7f3), Color(0xFFede9fe), Color(0xFFfee2e2)];

const _prio = {'normal': ['Normal', Color(0xFF9CA3AF)], 'important': ['Important', Color(0xFFFB923C)], 'very': ['Very important', Color(0xFFEF4444)]};

class _DevLogPageState extends State<DevLogPage> {
  List<Map<String, dynamic>> _rows = [];
  final Map<dynamic, TextEditingController> _tc = {};
  bool _loading = true;
  String _err = '';
  int? _palFor;
  dynamic _prFor;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final t in _dt.values) { t.cancel(); }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Adm.get('dev_log?select=*&order=pos.asc,id.asc') as List;
      _rows = r.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      _sort();
      for (final x in _rows) {
        _tc.putIfAbsent(x['id'], () => TextEditingController(text: ss(x['body'])));
      }
      if (mounted) setState(() { _loading = false; _err = ''; });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _err = '$e'; });
    }
  }

  /// newest on top, oldest at the bottom
  void _sort() => _rows.sort((a, b) {
        final c = ((b['pos'] as num?) ?? 0).compareTo((a['pos'] as num?) ?? 0);
        return c != 0 ? c : ((b['id'] as num?) ?? 0).compareTo((a['id'] as num?) ?? 0);
      });

  Future<void> _add([String kind = 'note']) async {
    try {
      final pos = _rows.isEmpty ? 1.0 : (_rows.map((r) => (r['pos'] as num?)?.toDouble() ?? 0).reduce((a, b) => a > b ? a : b) + 1);
      final r = await Adm.postRet('dev_log', {'kind': kind, 'pos': pos});
      final row = Map<String, dynamic>.from((r as List).first as Map);
      _tc[row['id']] = TextEditingController(text: '');
      if (mounted) setState(() { _rows.add(row); _sort(); });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  final Map<dynamic, Timer> _dt = {};
  void _patch(dynamic id, Map<String, dynamic> b, {bool debounce = false}) {
    final i = _rows.indexWhere((r) => r['id'] == id);
    if (i >= 0) _rows[i] = {..._rows[i], ...b};
    if (debounce) {
      _dt[id]?.cancel();
      _dt[id] = Timer(const Duration(milliseconds: 500), () => Adm.patch('dev_log?id=eq.$id', {...b, 'updated_at': DateTime.now().toUtc().toIso8601String()}).catchError((_) {}));
    } else {
      Adm.patch('dev_log?id=eq.$id', {...b, 'updated_at': DateTime.now().toUtc().toIso8601String()}).catchError((_) {});
    }
    if (mounted) setState(() {});
  }

  Future<void> _del(dynamic id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        title: const Text('تمسح الخلية دي؟', style: TextStyle(color: Th.cream)),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('امسح', style: TextStyle(color: Color(0xFFEF4444))))],
      ),
    );
    if (ok != true) return;
    try {
      await Adm.delete('dev_log?id=eq.$id');
      _tc.remove(id);
      if (mounted) setState(() => _rows.removeWhere((r) => r['id'] == id));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Widget _cell(Map<String, dynamic> r) {
    final id = r['id'];
    final done = r['done'] == true, isTodo = r['kind'] == 'todo';
    final pr = _prio.containsKey(ss(r['priority'])) ? ss(r['priority']) : 'normal';
    final cRaw = ss(r['color']);
    final col = cRaw.length == 7 && cRaw.startsWith('#') ? Color(int.parse('FF${cRaw.substring(1)}', radix: 16)) : null;
    return Container(
      width: 360,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
      decoration: BoxDecoration(color: col ?? const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: pr == 'normal' ? kGbd : (_prio[pr]![1] as Color), width: pr == 'normal' ? 1 : 1.6)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(isTodo ? '☐ To do' : 'ملاحظة', style: TextStyle(color: col != null ? Colors.black54 : kInk2, fontSize: 11, fontWeight: FontWeight.w800)),
          const Spacer(),
          GestureDetector(
            onTap: () => setState(() => _prFor = _prFor == id ? null : id),
            child: Container(
              margin: const EdgeInsetsDirectional.only(end: 4),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: _prio[pr]![1] as Color), color: pr == 'normal' ? null : (_prio[pr]![1] as Color).withOpacity(.18)),
              child: Text(pr == 'normal' ? 'Priority' : _prio[pr]![0] as String, style: TextStyle(color: col != null ? Colors.black87 : (pr == 'normal' ? kInk2 : _prio[pr]![1] as Color), fontSize: 10.5, fontWeight: FontWeight.w800)),
            ),
          ),
          if (isTodo) IconButton(visualDensity: VisualDensity.compact, onPressed: () => _patch(id, {'done': !done}), icon: Icon(done ? Icons.check_box : Icons.check_box_outline_blank, size: 18, color: col != null ? Colors.black54 : kAc)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: () => _patch(id, {'kind': isTodo ? 'note' : 'todo'}), icon: Icon(Icons.swap_horiz, size: 18, color: col != null ? Colors.black54 : kInk2)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: () => setState(() => _palFor = _palFor == id ? null : id), icon: Icon(Icons.palette_outlined, size: 18, color: col != null ? Colors.black54 : kInk2)),
          IconButton(visualDensity: VisualDensity.compact, onPressed: () => _del(id), icon: Icon(Icons.close, size: 18, color: col != null ? Colors.black54 : kInk2)),
        ]),
        if (_prFor == id)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Wrap(spacing: 6, children: [
              for (final e in _prio.entries)
                GestureDetector(
                  onTap: () { _patch(id, {'priority': e.key}); setState(() => _prFor = null); },
                  child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: e.value[1] as Color), color: pr == e.key ? (e.value[1] as Color).withOpacity(.25) : null), child: Text(e.value[0] as String, style: TextStyle(color: col != null ? Colors.black87 : Th.cream, fontSize: 11.5, fontWeight: FontWeight.w700))),
                ),
            ]),
          ),
        if (_palFor == id)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Wrap(spacing: 6, children: [
              for (final c in _colors)
                GestureDetector(
                  onTap: () { _patch(id, {'color': c == null ? null : '#${c.value.toRadixString(16).substring(2)}'}); setState(() => _palFor = null); },
                  child: Container(width: 20, height: 20, decoration: BoxDecoration(shape: BoxShape.circle, color: c ?? const Color(0xFF888888), border: Border.all(color: Colors.black26))),
                ),
            ]),
          ),
        TextField(
          controller: _tc[id],
          minLines: 1,
          maxLines: 8,
          style: TextStyle(color: col != null ? Colors.black87 : Th.cream, fontSize: 14, decoration: done ? TextDecoration.lineThrough : null),
          decoration: const InputDecoration(isDense: true, border: InputBorder.none, hintText: 'اكتب هنا…'),
          onChanged: (v) => _patch(id, {'body': v}, debounce: true),
        ),
        Text(ss(r['created_at']).length >= 10 ? ss(r['created_at']).substring(0, 10) : '', style: TextStyle(color: col != null ? Colors.black45 : kInk2, fontSize: 10)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: Th.cream));
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 40), children: [
        if (_err.isNotEmpty) Text('❌ $_err', style: const TextStyle(color: Color(0xFFFF8A8A))),
        Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
          OutlinedButton.icon(onPressed: () => _add('note'), icon: const Icon(Icons.add, size: 16), label: const Text('+ خلية')),
          OutlinedButton.icon(onPressed: () => _add('todo'), icon: const Icon(Icons.check_box_outlined, size: 16), label: const Text('+ To do')),
        ]),
        const SizedBox(height: 10),
        if (_rows.isEmpty) const Hint('مفيش حاجة لسه. ابدأ بملاحظة.'),
        Wrap(alignment: WrapAlignment.center, children: [for (final r in _rows) _cell(r)]),
      ]),
    );
  }
}
