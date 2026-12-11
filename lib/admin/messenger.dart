import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import 'adm.dart';
import 'chat.dart';
import 'ui.dart';

/// Messenger: every student conversation (trainee_messages). Loads the whole history, page by page, and checks the count.
class MessengerPage extends StatefulWidget {
  const MessengerPage({super.key});
  @override
  State<MessengerPage> createState() => _MessengerPageState();
}

class _MessengerPageState extends State<MessengerPage> {
  List<Map<String, dynamic>>? _all;
  List<Map<String, dynamic>> _students = [];
  int _server = -1;
  String _err = '', _q = '';
  Timer? _tm;

  @override
  void initState() {
    super.initState();
    _load();
    _tm = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  @override
  void dispose() {
    _tm?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        Adm.all('trainee_messages?select=*&order=id.asc'),
        Adm.count('trainee_messages?select=id'),
        Adm.get('basic_info?select=id,trainee,status_as_of_today&limit=2000'),
      ]);
      if (!mounted) return;
      setState(() {
        _all = r[0] as List<Map<String, dynamic>>;
        _server = r[1] as int;
        _students = (r[2] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _err = '';
      });
    } catch (e) {
      if (mounted && _all == null) setState(() => _err = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_err.isNotEmpty) return Center(child: Text('❌ $_err', style: const TextStyle(color: Th.cream)));
    if (_all == null) return const Center(child: CircularProgressIndicator(color: kAc));
    final by = <String, List<Map<String, dynamic>>>{};
    for (final m in _all!) {
      (by[ss(m['trainee'])] ??= []).add(m);
    }
    final ids = {for (final s in _students) ss(s['trainee']): '${s['id']}'};
    final names = <String>{...by.keys, ..._students.where((s) => ss(s['status_as_of_today']).toLowerCase().startsWith('active')).map((s) => ss(s['trainee']))}..removeWhere((n) => n.isEmpty);
    int un(String n) => (by[n] ?? []).where((m) => m['sender'] == 'trainee' && m['read_at'] == null).length;
    String last(String n) => (by[n] ?? []).isEmpty ? '' : ss(by[n]!.last['created_at']);
    final list = names.where((n) => _q.isEmpty || n.toLowerCase().contains(_q.toLowerCase())).toList()
      ..sort((a, b) {
        final y = last(b).compareTo(last(a));
        return y != 0 ? y : a.compareTo(b);
      });
    final ok = _server < 0 || _server == _all!.length;
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 30), children: [
        TextField(onChanged: (v) => setState(() => _q = v), style: const TextStyle(color: Th.cream), decoration: InputDecoration(hintText: 'دوّر على طالب…', hintStyle: const TextStyle(color: kInk2), prefixIcon: const Icon(Icons.search, color: kInk2), isDense: true, filled: true, fillColor: const Color(0x0DFFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kGbd)))),
        Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('${_all!.length} رسالة · ${by.length} محادثة${ok ? ' · كله اتحمّل ✓' : ' · ⚠ السيرفر فيه $_server'}', style: TextStyle(color: ok ? kInk2 : const Color(0xFFF87171), fontSize: 12))),
        for (final n in list)
          GestureDetector(
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(name: n, id: ids[n], count: (by[n] ?? []).length)));
              _load();
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd)),
              child: Row(children: [
                CircleAvatar(radius: 20, backgroundColor: const Color(0x1FFFFFFF), child: Text(n[0].toUpperCase(), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800))),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(n, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 15)),
                  Text((by[n] ?? []).isEmpty ? 'مفيش رسايل' : '${by[n]!.last['sender'] == 'trainer' ? 'أنت: ' : ''}${prevOf(by[n]!.last)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk2, fontSize: 12.5)),
                ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (last(n).isNotEmpty) Text(hhmm(tOf(last(n))), style: const TextStyle(color: kInk2, fontSize: 11)),
                  if (un(n) > 0) Container(margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: kAc, borderRadius: BorderRadius.circular(99)), child: Text('${un(n)}', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 11))),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }
}
