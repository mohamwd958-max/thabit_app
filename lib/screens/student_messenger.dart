import 'dart:async';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'student_api.dart';

/// Native Messenger: the student's chat with his trainer (same data as the website's Messenger).
class StudentMessenger extends StatefulWidget {
  final String token;
  final void Function(String feature) openWeb;
  const StudentMessenger({super.key, required this.token, required this.openWeb});
  @override
  State<StudentMessenger> createState() => _StudentMessengerState();
}

class _StudentMessengerState extends State<StudentMessenger> with WidgetsBindingObserver {
  List<Map<String, dynamic>> _msgs = [];
  final _in = TextEditingController();
  final _sc = ScrollController();
  Timer? _t;
  bool _sending = false, _first = true;
  String _err = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _t = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _t?.cancel();
    _in.dispose();
    _sc.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await trpc('trainee_msg_list', widget.token, {'p_after': 0});
      if (r is Map && r['ok'] == true && r['messages'] is List) {
        final l = [for (final m in r['messages'] as List) Map<String, dynamic>.from(m as Map)];
        final grew = l.length != _msgs.length;
        if (!mounted) return;
        setState(() {
          _msgs = l;
          _err = '';
        });
        if (l.any((m) => m['sender'] == 'trainer' && m['read_at'] == null)) {
          trpc('trainee_msg_mark_read', widget.token).catchError((_) {});
        }
        if (grew || _first) {
          _first = false;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_sc.hasClients) _sc.jumpTo(_sc.position.maxScrollExtent);
          });
        }
      } else if (mounted) {
        setState(() => _err = 'مفيش اتصال بالرسايل دلوقتي.');
      }
    } catch (_) {
      if (mounted) setState(() => _err = 'مفيش اتصال بالنت.');
    }
  }

  Future<void> _send() async {
    final b = _in.text.trim();
    if (b.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final r = await trpc('trainee_msg_send', widget.token, {'p_kind': 'text', 'p_body': b});
      if (r is Map && r['ok'] == false) throw Exception('${r['reason']}');
      _in.clear();
      await _load();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الرسالة ماتبعتتش، جرّب تاني.')));
    }
    if (mounted) setState(() => _sending = false);
  }

  String _time(dynamic v) {
    final d = DateTime.tryParse('$v')?.toLocal();
    if (d == null) return '';
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  Widget _bubble(Map<String, dynamic> m) {
    final mine = m['sender'] != 'trainer';
    final kind = '${m['kind'] ?? 'text'}';
    final media = kind == 'audio' || kind == 'image' || kind == 'file' || kind == 'video';
    final body = media ? (kind == 'audio' ? '🎤 رسالة صوتية' : kind == 'image' ? '🖼 صورة' : '📎 ملف') : '${m['body'] ?? ''}';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onTap: media ? () => widget.openWeb('messenger') : null,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .8),
          margin: const EdgeInsets.symmetric(vertical: 2),
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 5),
          decoration: BoxDecoration(color: mine ? const Color(0xFF005C4B) : const Color(0xFF202C33), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if ('${m['quote'] ?? ''}'.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: const BoxDecoration(color: Color(0x38000000), border: Border(right: BorderSide(color: Color(0xFF1FB6FF), width: 3))),
                child: Text('${m['quote']}', style: const TextStyle(fontSize: 12, color: Color(0xFFC5D0D6))),
              ),
            Text(body, textDirection: TextDirection.rtl, style: const TextStyle(fontSize: 15, color: Color(0xFFE9EDEF), height: 1.4)),
            const SizedBox(height: 2),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(_time(m['created_at']), style: const TextStyle(fontSize: 10, color: Color(0x99E9EDEF))),
              if (mine) ...[const SizedBox(width: 4), Icon(Icons.done_all, size: 13, color: m['read_at'] != null ? const Color(0xFF53BDEB) : const Color(0xFF8696A0))],
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Th.card,
          title: const Text('الماسنجر', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
        ),
        body: Column(children: [
          if (_err.isNotEmpty) Container(width: double.infinity, color: const Color(0x33EF4444), padding: const EdgeInsets.all(6), child: Text(_err, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))),
          Expanded(
            child: _msgs.isEmpty
                ? const Center(child: Text('ابدأ المحادثة مع المدرّب.', style: TextStyle(color: Th.muted)))
                : ListView(controller: _sc, padding: const EdgeInsets.all(10), children: [for (final m in _msgs) _bubble(m)]),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Row(children: [
                IconButton(onPressed: () => widget.openWeb('messenger'), icon: const Icon(Icons.attach_file, color: Th.muted), tooltip: 'صوت / صور'),
                Expanded(
                  child: TextField(
                    controller: _in,
                    minLines: 1,
                    maxLines: 5,
                    textDirection: TextDirection.rtl,
                    decoration: InputDecoration(
                      hintText: 'اكتب رسالة',
                      filled: true,
                      fillColor: Th.pill,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                CircleAvatar(
                  backgroundColor: const Color(0xFF00A884),
                  child: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : IconButton(onPressed: _send, icon: const Icon(Icons.send, color: Colors.white, size: 20)),
                ),
              ]),
            ),
          ),
        ]),
      );
}
