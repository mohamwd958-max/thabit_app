import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../api.dart';
import '../theme.dart';
import 'student_api.dart';
import 'student_groups.dart';

String _randTag() {
  final r = math.Random();
  return List.generate(6, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[r.nextInt(36)]).join();
}

String _mime(String ext) => const {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'gif': 'image/gif',
      'm4a': 'audio/mp4',
    }[ext.toLowerCase()] ??
    'application/octet-stream';

/// Native Messenger: the student's chat with his trainer (same data as the website's Messenger,
/// through the same trainee_msg_* RPCs). Text, photos (camera/gallery) and voice notes are fully
/// native here; anything not ported yet (reactions, edit/delete, pinned tasks...) falls back to
/// the full web version via widget.openWeb('messenger').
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

  String? _folder;
  final _rec = AudioRecorder();
  bool _recording = false;
  int _recS = 0;
  Timer? _recT;
  final ja.AudioPlayer _player = ja.AudioPlayer();
  String? _playingId;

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
    _recT?.cancel();
    _player.dispose();
    _rec.dispose();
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

  // ---- media (photo / voice): same bucket + path-prefix rule the website's trainee side uses
  Future<String?> _folderId() async {
    if (_folder != null) return _folder;
    try {
      final r = await trpc('trainee_msg_folder', widget.token);
      if (r is String && r.length == 32) _folder = r;
    } catch (_) {}
    return _folder;
  }

  Future<void> _sendMedia(String kind, File f, String ext, {int dur = 0}) async {
    try {
      final folder = await _folderId();
      if (folder == null) throw Exception('no folder');
      final path = '$folder/${DateTime.now().millisecondsSinceEpoch}-${_randTag()}.$ext';
      final up = await http.post(
        Uri.parse('$sbUrl/storage/v1/object/messenger/$path'),
        headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': _mime(ext), 'x-upsert': 'false'},
        body: await f.readAsBytes(),
      );
      if (up.statusCode >= 300) throw Exception('upload ${up.statusCode}');
      final r = await trpc('trainee_msg_send', widget.token, {'p_kind': kind, 'p_path': path, 'p_duration': dur == 0 ? null : dur});
      if (r is Map && r['ok'] == false) throw Exception('rpc');
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ما اتبعتش: $e')));
    }
  }

  Future<void> _attach() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined, color: Th.cream), title: const Text('كاميرا', style: TextStyle(color: Th.cream)), onTap: () => Navigator.pop(c, 'camera')),
          ListTile(leading: const Icon(Icons.image_outlined, color: Th.cream), title: const Text('صورة من المعرض', style: TextStyle(color: Th.cream)), onTap: () => Navigator.pop(c, 'gallery')),
          ListTile(leading: const Icon(Icons.open_in_browser, color: Th.cream), title: const Text('النسخة الكاملة (ردود فعل، تثبيت...)', style: TextStyle(color: Th.cream)), onTap: () => Navigator.pop(c, 'web')),
        ]),
      ),
    );
    if (choice == 'camera') {
      final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 82, maxWidth: 1600);
      if (x != null) await _sendMedia('image', File(x.path), 'jpg');
    } else if (choice == 'gallery') {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1600);
      if (x != null) await _sendMedia('image', File(x.path), (x.path.split('.').last).toLowerCase());
    } else if (choice == 'web') {
      widget.openWeb('messenger');
    }
  }

  Future<void> _recStart() async {
    try {
      if (!await _rec.hasPermission()) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اسمح للمايك عشان تسجّل')));
        return;
      }
      final dir = await getTemporaryDirectory();
      await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 22050, numChannels: 1), path: '${dir.path}/vn-${DateTime.now().millisecondsSinceEpoch}.m4a');
      HapticFeedback.mediumImpact();
      setState(() {
        _recording = true;
        _recS = 0;
      });
      _recT = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recS++);
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('التسجيل ما بدأش: $e')));
    }
  }

  Future<void> _recStop({required bool send}) async {
    _recT?.cancel();
    String? p;
    try {
      p = await _rec.stop();
    } catch (_) {}
    if (mounted) setState(() => _recording = false);
    if (p == null) return;
    if (!send || _recS < 1) {
      File(p).delete().catchError((_) => File(p!));
      return;
    }
    final dur = _recS;
    await _sendMedia('audio', File(p), 'm4a', dur: dur);
  }

  Future<void> _playAudio(Map<String, dynamic> m) async {
    final id = '${m['id']}';
    final url = '${m['url'] ?? ''}';
    if (url.isEmpty) return;
    if (_playingId == id) {
      await _player.pause();
      if (mounted) setState(() => _playingId = null);
      return;
    }
    try {
      await _player.setUrl(url);
      if (mounted) setState(() => _playingId = id);
      await _player.play();
      _player.playerStateStream.firstWhere((s) => s.processingState == ja.ProcessingState.completed).then((_) {
        if (mounted) setState(() => _playingId = null);
      });
    } catch (_) {}
  }

  void _openImage(String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog(backgroundColor: Colors.black, insetPadding: const EdgeInsets.all(12), child: InteractiveViewer(child: Image.network(url))),
    );
  }

  String _time(dynamic v) {
    final d = DateTime.tryParse('$v')?.toLocal();
    if (d == null) return '';
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  Widget _mediaContent(Map<String, dynamic> m, String kind, bool mine) {
    final url = '${m['url'] ?? ''}';
    if (kind == 'image' && url.isNotEmpty) {
      return ClipRRect(borderRadius: BorderRadius.circular(10), child: GestureDetector(onTap: () => _openImage(url), child: Image.network(url, width: 190, fit: BoxFit.cover)));
    }
    if (kind == 'audio' && url.isNotEmpty) {
      final playing = _playingId == '${m['id']}';
      final dur = (m['duration_s'] as num?)?.toInt() ?? 0;
      return Row(mainAxisSize: MainAxisSize.min, children: [
        GestureDetector(
          onTap: () => _playAudio(m),
          child: Container(width: 30, height: 30, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x33FFFFFF)), child: Icon(playing ? Icons.pause : Icons.play_arrow, size: 16, color: Th.cream)),
        ),
        const SizedBox(width: 8),
        Text('${dur ~/ 60}:${(dur % 60).toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 13, color: Color(0xFFE9EDEF))),
      ]);
    }
    // file / video / anything not yet native: show a placeholder, tap opens the full web version
    final label = kind == 'file' ? '📎 ملف' : kind == 'video' ? '🎬 فيديو' : '${m['body'] ?? ''}';
    return GestureDetector(onTap: () => widget.openWeb('messenger'), child: Text(label, textDirection: TextDirection.rtl, style: const TextStyle(fontSize: 15, color: Color(0xFFE9EDEF), height: 1.4)));
  }

  Widget _bubble(Map<String, dynamic> m) {
    final mine = m['sender'] != 'trainer';
    final kind = '${m['kind'] ?? 'text'}';
    final isText = kind == 'text';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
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
          isText ? Text('${m['body'] ?? ''}', textDirection: TextDirection.rtl, style: const TextStyle(fontSize: 15, color: Color(0xFFE9EDEF), height: 1.4)) : _mediaContent(m, kind, mine),
          const SizedBox(height: 2),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(_time(m['created_at']), style: const TextStyle(fontSize: 10, color: Color(0x99E9EDEF))),
            if (mine) ...[const SizedBox(width: 4), Icon(Icons.done_all, size: 13, color: m['read_at'] != null ? const Color(0xFF53BDEB) : const Color(0xFF8696A0))],
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Th.card,
          title: const Text('الماسنجر', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          actions: [
            IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
            PopupMenuButton<String>(
              onSelected: (v) => Navigator.push(context, MaterialPageRoute(builder: (_) => v == 'acc' ? StudentAccountPage(token: widget.token) : StudentGroupsPage(token: widget.token))),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'acc', child: Text('My account')),
                PopupMenuItem(value: 'grp', child: Text('المجموعات')),
              ],
            ),
          ],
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
              child: _recording
                  ? Row(children: [
                      const Icon(Icons.fiber_manual_record, color: Colors.red, size: 14),
                      const SizedBox(width: 8),
                      Text('${_recS ~/ 60}:${(_recS % 60).toString().padLeft(2, '0')}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700)),
                      const Spacer(),
                      IconButton(onPressed: () => _recStop(send: false), icon: const Icon(Icons.delete_outline, color: Th.muted)),
                      IconButton(onPressed: () => _recStop(send: true), icon: const Icon(Icons.send, color: Color(0xFF4ADE80))),
                    ])
                  : Row(children: [
                      IconButton(onPressed: _attach, icon: const Icon(Icons.attach_file, color: Th.muted), tooltip: 'صورة'),
                      Expanded(
                        child: TextField(
                          controller: _in,
                          minLines: 1,
                          maxLines: 5,
                          textDirection: TextDirection.rtl,
                          onChanged: (_) => setState(() {}),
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
                        child: _sending
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : IconButton(
                                onPressed: _in.text.trim().isEmpty ? _recStart : _send,
                                icon: Icon(_in.text.trim().isEmpty ? Icons.mic_none : Icons.send, color: Colors.white, size: 20),
                              ),
                      ),
                    ]),
            ),
          ),
        ]),
      );
}
