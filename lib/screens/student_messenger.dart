import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import '../admin/chat.dart' show ChatVoice, Emo;
import '../api.dart';
import '../theme.dart';
import 'student_api.dart';

const _emojis = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

/// Native Messenger: the student's chat with his trainer (same data as the website's Messenger).
class StudentMessenger extends StatefulWidget {
  final String token;
  final void Function(String feature) openWeb;
  const StudentMessenger({super.key, required this.token, required this.openWeb});
  @override
  State<StudentMessenger> createState() => _StudentMessengerState();
}

class _StudentMessengerState extends State<StudentMessenger> with WidgetsBindingObserver {
  List<Map<String, dynamic>> _msgs = [], _marks = [], _pins = [];
  final _in = TextEditingController();
  final _sc = ScrollController();
  final _keys = <String, GlobalKey>{};
  final _rec = AudioRecorder();
  Timer? _t, _recT;
  bool _sending = false, _first = true, _fg = true, _online = false, _recording = false, _atBottom = true, _typOn = false;
  String _err = '', _typ = '', _quote = '', _hl = '', _folder = '', _sig = '';
  int? _replyId;
  int _recS = 0;
  DateTime? _seen;
  DateTime _typSent = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sc.addListener(() => _atBottom = !_sc.hasClients || _sc.position.pixels >= _sc.position.maxScrollExtent - 90);
    _tick();
    _t = Timer.periodic(const Duration(seconds: 4), (_) => _tick());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    _fg = s == AppLifecycleState.resumed;
    if (_fg) _tick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _t?.cancel();
    _recT?.cancel();
    if (_typOn) trpc('trainee_typing_set', widget.token, {'p_kind': ''}).catchError((_) {});
    _rec.dispose();
    _in.dispose();
    _sc.dispose();
    super.dispose();
  }

  String _s(dynamic v) => v == null ? '' : '$v';

  Future<void> _tick() async {
    await _load();
    await _side();
    _stickBottom();
  }

  void _stickBottom() {
    final last = _msgs.isEmpty ? '' : _s(_msgs.last['id']);
    final sig = '${_msgs.length}|$last|${_s(_lastActMark()?['at'])}';
    if (sig == _sig && !_first) return;
    _sig = sig;
    final go = _first || _atBottom;
    _first = false;
    if (!go) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_sc.hasClients) _sc.jumpTo(_sc.position.maxScrollExtent);
    });
  }

  Future<void> _load() async {
    try {
      final r = await trpc('trainee_msg_list', widget.token, {'p_after': 0});
      if (r is Map && r['ok'] == true && r['messages'] is List) {
        final l = [for (final m in r['messages'] as List) Map<String, dynamic>.from(m as Map)];
        if (!mounted) return;
        setState(() {
          _msgs = l;
          _err = '';
        });
        if (_fg && l.any((m) => m['sender'] == 'trainer' && m['read_at'] == null)) {
          trpc('trainee_msg_mark_read', widget.token).catchError((_) {});
        }
      } else if (mounted) {
        setState(() => _err = 'مفيش اتصال بالرسايل دلوقتي.');
      }
    } catch (_) {
      if (mounted) setState(() => _err = 'مفيش اتصال بالنت.');
    }
  }

  /// marks (reactions / deleted / edited), pins, online and typing: refreshed together.
  Future<void> _side() async {
    try {
      final r = await trpc('trainee_msg_marks_list', widget.token);
      if (r is Map && r['ok'] == true && r['marks'] is List) _marks = [for (final m in r['marks'] as List) Map<String, dynamic>.from(m as Map)];
    } catch (_) {}
    try {
      final r = await trpc('trainee_msg_pins', widget.token);
      if (r is Map && r['ok'] == true && r['pins'] is List) _pins = [for (final m in r['pins'] as List) Map<String, dynamic>.from(m as Map)];
    } catch (_) {}
    try {
      final r = await trpc('trainee_presence_ping', widget.token, {'p_active': _fg});
      if (r is Map && r['ok'] == true) {
        _online = r['trainer_online'] == true;
        _seen = DateTime.tryParse(_s(r['trainer_seen_at']))?.toLocal();
      }
    } catch (_) {}
    try {
      final r = await trpc('trainee_typing_get', widget.token);
      _typ = r is String ? r : '';
    } catch (_) {}
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------------------- marks helpers
  String _react(String id, String side) {
    String e = '';
    for (final k in _marks) {
      if (k['kind'] == 'react' && _s(k['message_id']) == id && k['side'] == side) e = _s(k['emoji']);
    }
    return e;
  }

  bool _deleted(String id) => _marks.any((k) => k['kind'] == 'del_all' && _s(k['message_id']) == id);

  String? _edited(String id) {
    String? b;
    for (final k in _marks) {
      if (k['kind'] == 'edit' && _s(k['message_id']) == id) b = _s(k['body']);
    }
    return b;
  }

  Map<String, dynamic>? _lastActMark() {
    if (_msgs.isEmpty) return null;
    final lastAt = DateTime.tryParse(_s(_msgs.last['created_at']));
    Map<String, dynamic>? best;
    DateTime? bt;
    for (final k in _marks) {
      if (k['kind'] != 'react') continue;
      final a = DateTime.tryParse(_s(k['at']));
      if (a == null) continue;
      if (bt == null || a.isAfter(bt)) {
        best = k;
        bt = a;
      }
    }
    if (best == null || lastAt == null || !bt!.isAfter(lastAt)) return null;
    return best;
  }

  String _preview(Map m) {
    final k = _s(m['kind']);
    if (k == 'audio') return '🎤 رسالة صوتية';
    if (k == 'image') return '🖼 صورة';
    if (k == 'file') return '📎 ملف';
    if (k == 'video') return '🎬 فيديو';
    final b = _s(_edited(_s(m['id'])) ?? m['body']).replaceAll('\n', ' ');
    return b.length > 50 ? '${b.substring(0, 50)}…' : b;
  }

  Map<String, dynamic>? _msgById(String id) {
    for (final m in _msgs) {
      if (_s(m['id']) == id) return m;
    }
    return null;
  }

  Future<void> _jump(String id) async {
    final c = _keys[id]?.currentContext;
    if (c == null) return;
    await Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 350), alignment: .35, curve: Curves.easeOut);
    if (!mounted) return;
    setState(() => _hl = id);
    Future.delayed(const Duration(milliseconds: 1300), () {
      if (mounted) setState(() => _hl = '');
    });
  }

  // ---------------------------------------------------------------- sending
  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  void _typing() {
    final has = _in.text.trim().isNotEmpty;
    if (has && DateTime.now().difference(_typSent).inSeconds >= 3) {
      _typSent = DateTime.now();
      _typOn = true;
      trpc('trainee_typing_set', widget.token, {'p_kind': 'typing'}).catchError((_) {});
    } else if (!has && _typOn) {
      _typOn = false;
      trpc('trainee_typing_set', widget.token, {'p_kind': ''}).catchError((_) {});
    }
  }

  Future<void> _send({String kind = 'text', String? body, String? path, int? dur}) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final r = await trpc('trainee_msg_send', widget.token, {
        'p_kind': kind,
        if (body != null) 'p_body': body,
        if (path != null) 'p_path': path,
        if (dur != null) 'p_duration': dur,
        if (_replyId != null) 'p_reply_to': _replyId,
        if (_quote.isNotEmpty) 'p_quote': _quote,
      });
      if (r is Map && r['ok'] == false) throw Exception('${r['reason']}');
      if (kind == 'text') _in.clear();
      _typOn = false;
      trpc('trainee_typing_set', widget.token, {'p_kind': ''}).catchError((_) {});
      setState(() {
        _quote = '';
        _replyId = null;
      });
      _atBottom = true;
      await _load();
      _stickBottom();
    } catch (_) {
      _toast('الرسالة ماتبعتتش، جرّب تاني.');
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<String> _upload(List<int> bytes, String ext, String type) async {
    if (_folder.isEmpty) {
      final f = await trpc('trainee_msg_folder', widget.token);
      if (f is! String || !RegExp(r'^[0-9a-f]{32}$').hasMatch(f)) throw Exception('auth');
      _folder = f;
    }
    final path = '$_folder/${DateTime.now().millisecondsSinceEpoch}-${(DateTime.now().microsecond * 7919 % 1679616).toRadixString(36)}.$ext';
    final r = await http.post(Uri.parse('$sbUrl/storage/v1/object/messenger/$path'), headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': type, 'x-upsert': 'false'}, body: bytes);
    if (r.statusCode >= 300) throw Exception('upload ${r.statusCode}');
    return path;
  }

  Future<void> _pickImage(ImageSource src) async {
    try {
      final x = await ImagePicker().pickImage(source: src, imageQuality: 82, maxWidth: 1600);
      if (x == null) return;
      final ext = x.path.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
      final path = await _upload(await x.readAsBytes(), ext, ext == 'png' ? 'image/png' : 'image/jpeg');
      await _send(kind: 'image', path: path);
    } catch (e) {
      _toast('الصورة ماتبعتتش، جرّب تاني.');
    }
  }

  void _attach() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Th.card,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_outlined, color: Th.cream), title: const Text('صورة من المعرض', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _pickImage(ImageSource.gallery); }),
          ListTile(leading: const Icon(Icons.photo_camera_outlined, color: Th.cream), title: const Text('كاميرا', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _pickImage(ImageSource.camera); }),
        ]),
      ),
    );
  }

  // ---------------------------------------------------------------- voice
  Future<void> _recStart() async {
    try {
      if (!await _rec.hasPermission()) return _toast('اسمح للمايك عشان تسجّل');
      final dir = await getTemporaryDirectory();
      await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 22050, numChannels: 1), path: '${dir.path}/vn-${DateTime.now().millisecondsSinceEpoch}.m4a');
      HapticFeedback.mediumImpact();
      setState(() {
        _recording = true;
        _recS = 0;
      });
      trpc('trainee_typing_set', widget.token, {'p_kind': 'recording'}).catchError((_) {});
      _recT = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => _recS++);
        if (_recS % 3 == 0) trpc('trainee_typing_set', widget.token, {'p_kind': 'recording'}).catchError((_) {});
      });
    } catch (e) {
      _toast('التسجيل ما بدأش.');
    }
  }

  Future<void> _recStop(bool send) async {
    _recT?.cancel();
    final secs = _recS;
    String? p;
    try {
      p = await _rec.stop();
    } catch (_) {}
    setState(() => _recording = false);
    trpc('trainee_typing_set', widget.token, {'p_kind': ''}).catchError((_) {});
    if (p == null) return;
    if (!send || secs < 1) {
      File(p).delete().catchError((_) => File(p!));
      return;
    }
    setState(() => _sending = true);
    try {
      final path = await _upload(await File(p).readAsBytes(), 'm4a', 'audio/mp4');
      setState(() => _sending = false);
      await _send(kind: 'audio', path: path, dur: secs);
    } catch (_) {
      if (mounted) setState(() => _sending = false);
      _toast('الصوت ماتبعتش، جرّب تاني.');
    }
  }

  // ---------------------------------------------------------------- menu / reactions
  Future<void> _mark(Map m, String kind, [String? emoji]) async {
    try {
      await trpc('trainee_msg_mark', widget.token, {'p_message_id': _s(m['id']), 'p_kind': kind, if (emoji != null) 'p_emoji': emoji});
      await _side();
      _stickBottom();
    } catch (_) {
      _toast('التفاعل ماتسجّلش.');
    }
  }

  void _reply(Map m) {
    setState(() {
      _replyId = int.tryParse(_s(m['id']));
      _quote = _preview(m);
    });
  }

  void _menu(Map<String, dynamic> m) {
    final id = _s(m['id']);
    final cur = _react(id, 'trainee');
    showModalBottomSheet(
      context: context,
      backgroundColor: Th.card,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final e in _emojis)
                GestureDetector(
                  onTap: () { Navigator.pop(c); _mark(m, cur == e ? 'unreact' : 'react', cur == e ? null : e); },
                  child: Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(shape: BoxShape.circle, color: cur == e ? const Color(0x33FFFFFF) : null), child: Emo(e, size: 28)),
                ),
            ]),
          ),
          if (!_deleted(id)) ListTile(leading: const Icon(Icons.reply, color: Th.cream), title: const Text('رد', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _reply(m); }),
          if (_s(m['kind']) == 'text' && !_deleted(id)) ListTile(leading: const Icon(Icons.copy, color: Th.cream), title: const Text('نسخ', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); Clipboard.setData(ClipboardData(text: _s(_edited(id) ?? m['body']))); _toast('اتنسخ ✓'); }),
        ]),
      ),
    );
  }

  // ---------------------------------------------------------------- UI
  String _time(dynamic v) {
    final d = DateTime.tryParse('$v')?.toLocal();
    if (d == null) return '';
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _open(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Widget _content(Map<String, dynamic> m, String id) {
    final kind = _s(m['kind']).isEmpty ? 'text' : _s(m['kind']);
    final url = _s(m['url']);
    if (_deleted(id)) return const Text('تم حذف هذه الرسالة', style: TextStyle(fontSize: 14, color: Color(0x99E9EDEF), fontStyle: FontStyle.italic));
    if (kind == 'audio') return ChatVoice(url: url, dur: int.tryParse(_s(m['duration_s'])) ?? 0, seed: int.tryParse(id) ?? id.hashCode);
    if (kind == 'image' && url.isNotEmpty) {
      return GestureDetector(
        onTap: () => showDialog(context: context, builder: (c) => GestureDetector(onTap: () => Navigator.pop(c), child: Container(color: Colors.black, child: InteractiveViewer(child: Center(child: Image.network(url)))))),
        child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(url, width: 220, fit: BoxFit.cover, loadingBuilder: (c, w, p) => p == null ? w : const SizedBox(width: 220, height: 140, child: Center(child: CircularProgressIndicator(strokeWidth: 2))), errorBuilder: (_, __, ___) => const SizedBox(width: 220, height: 60, child: Center(child: Text('الصورة مش بتفتح', style: TextStyle(color: Th.muted)))))),
      );
    }
    if ((kind == 'file' || kind == 'video') && url.isNotEmpty) {
      return GestureDetector(onTap: () => _open(url), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.attach_file, size: 18, color: Color(0xFFE9EDEF)), const SizedBox(width: 4), Text(kind == 'video' ? 'فيديو' : 'ملف', style: const TextStyle(color: Color(0xFF53BDEB), decoration: TextDecoration.underline))]));
    }
    final body = _s(_edited(id) ?? m['body']);
    final link = RegExp(r'https?://\S+').firstMatch(body)?.group(0);
    final t = Text(body, textDirection: TextDirection.rtl, style: TextStyle(fontSize: 15, color: link != null ? const Color(0xFF8AB4F8) : const Color(0xFFE9EDEF), height: 1.4));
    return link == null ? t : GestureDetector(onTap: () => _open(link), child: t);
  }

  Widget _bubble(Map<String, dynamic> m) {
    final id = _s(m['id']);
    final mine = m['sender'] != 'trainer';
    final key = _keys.putIfAbsent(id, () => GlobalKey());
    final reacts = [_react(id, 'trainer'), _react(id, 'trainee')].where((e) => e.isNotEmpty).toList();
    final q = _s(m['quote']);
    final hl = _hl == id;
    return Align(
      key: key,
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _menu(m),
        onHorizontalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0).abs() > 350 && !_deleted(id)) _reply(m);
        },
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .8),
          margin: EdgeInsets.only(top: 2, bottom: reacts.isEmpty ? 2 : 12),
          child: Stack(clipBehavior: Clip.none, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.fromLTRB(10, 7, 10, 5),
              decoration: BoxDecoration(color: hl ? const Color(0xFF3A6F62) : (mine ? const Color(0xFF005C4B) : const Color(0xFF202C33)), borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                if (q.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      final r = _s(m['reply_to']);
                      if (r.isNotEmpty) _jump(r);
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: const BoxDecoration(color: Color(0x38000000), border: Border(right: BorderSide(color: Color(0xFF1FB6FF), width: 3))),
                      child: Text(q, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Color(0xFFC5D0D6))),
                    ),
                  ),
                _content(m, id),
                const SizedBox(height: 2),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  if (_edited(id) != null) const Text('معدّلة · ', style: TextStyle(fontSize: 10, color: Color(0x99E9EDEF))),
                  Text(_time(m['created_at']), style: const TextStyle(fontSize: 10, color: Color(0x99E9EDEF))),
                  if (mine) ...[
                    const SizedBox(width: 4),
                    Icon(m['read_at'] != null || m['delivered_at'] != null ? Icons.done_all : Icons.done, size: 13, color: m['read_at'] != null ? const Color(0xFF53BDEB) : const Color(0xFF8696A0)),
                  ],
                ]),
              ]),
            ),
            if (reacts.isNotEmpty)
              Positioned(
                bottom: -12,
                right: mine ? 8 : null,
                left: mine ? null : 8,
                child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), decoration: BoxDecoration(color: const Color(0xFF111B21), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x33FFFFFF))), child: Row(mainAxisSize: MainAxisSize.min, children: [for (final e in reacts) Emo(e, size: 15)])),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _pinBar() {
    if (_pins.isEmpty) return const SizedBox.shrink();
    return Container(
      color: Th.card,
      child: Column(children: [
        for (final p in _pins)
          InkWell(
            onTap: () {
              final id = _s(p['message_id']);
              if (id.isNotEmpty) _jump(id);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(children: [
                Icon(p['kind'] == 'pin' ? Icons.push_pin_outlined : Icons.task_alt, size: 15, color: Th.acc),
                const SizedBox(width: 8),
                Expanded(child: Text(_s(p['title']).isNotEmpty ? _s(p['title']) : (_msgById(_s(p['message_id'])) != null ? _preview(_msgById(_s(p['message_id']))!) : 'مثبّتة'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Th.cream))),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _lastAct() {
    final k = _lastActMark();
    if (k == null) return const SizedBox.shrink();
    final msg = _msgById(_s(k['message_id']));
    if (msg == null) return const SizedBox.shrink();
    final who = k['side'] == 'trainee' ? 'إنت' : 'المدرب';
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Center(
        child: GestureDetector(
          onTap: () => _jump(_s(k['message_id'])),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(color: const Color(0xFF182229), borderRadius: BorderRadius.circular(14)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('$who تفاعل ', style: const TextStyle(fontSize: 11.5, color: Color(0xFFA9B5BC))),
              Emo(_s(k['emoji']), size: 14),
              Flexible(child: Text(' على «${_preview(msg)}»', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Color(0xFFA9B5BC)))),
            ]),
          ),
        ),
      ),
    );
  }

  String get _status {
    if (_typ == 'typing') return 'بيكتب...';
    if (_typ == 'recording') return 'بيسجّل صوت...';
    if (_online) return 'أونلاين';
    if (_seen != null) return 'آخر ظهور ${_time(_seen!.toUtc().toIso8601String())}';
    return '';
  }

  String _mm(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  Widget _inputBar() {
    if (_recording) {
      return Row(children: [
        IconButton(onPressed: () => _recStop(false), icon: const Icon(Icons.delete_outline, color: Th.danger)),
        const Icon(Icons.fiber_manual_record, size: 12, color: Th.danger),
        const SizedBox(width: 6),
        Text(_mm(_recS), style: const TextStyle(color: Th.cream, fontSize: 15)),
        const Spacer(),
        CircleAvatar(backgroundColor: const Color(0xFF00A884), child: IconButton(onPressed: () => _recStop(true), icon: const Icon(Icons.send, color: Colors.white, size: 20))),
      ]);
    }
    final has = _in.text.trim().isNotEmpty;
    return Row(children: [
      IconButton(onPressed: _attach, icon: const Icon(Icons.attach_file, color: Th.muted), tooltip: 'صورة'),
      Expanded(
        child: TextField(
          controller: _in,
          minLines: 1,
          maxLines: 5,
          textDirection: TextDirection.rtl,
          onChanged: (_) {
            setState(() {});
            _typing();
          },
          decoration: InputDecoration(hintText: 'اكتب رسالة', filled: true, fillColor: Th.pill, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)),
        ),
      ),
      const SizedBox(width: 6),
      CircleAvatar(
        backgroundColor: const Color(0xFF00A884),
        child: _sending
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : IconButton(onPressed: has ? () => _send(body: _in.text.trim()) : _recStart, icon: Icon(has ? Icons.send : Icons.mic, color: Colors.white, size: 20)),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final st = _status;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Th.card,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('المدرّب', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          if (st.isNotEmpty) Text(st, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: (_typ.isNotEmpty || _online) ? const Color(0xFF34D399) : Th.muted)),
        ]),
        actions: [IconButton(onPressed: _tick, icon: const Icon(Icons.refresh))],
      ),
      body: Column(children: [
        if (_err.isNotEmpty) Container(width: double.infinity, color: const Color(0x33EF4444), padding: const EdgeInsets.all(6), child: Text(_err, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12))),
        _pinBar(),
        Expanded(
          child: _msgs.isEmpty
              ? const Center(child: Text('ابدأ المحادثة مع المدرّب.', style: TextStyle(color: Th.muted)))
              : SingleChildScrollView(controller: _sc, padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final m in _msgs) _bubble(m), _lastAct()])),
        ),
        if (_quote.isNotEmpty)
          Container(
            color: Th.card,
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            child: Row(children: [
              const Icon(Icons.reply, size: 16, color: Th.acc),
              const SizedBox(width: 8),
              Expanded(child: Text(_quote, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Th.cream))),
              IconButton(onPressed: () => setState(() { _quote = ''; _replyId = null; }), icon: const Icon(Icons.close, size: 18, color: Th.muted)),
            ]),
          ),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 8), child: _inputBar())),
      ]),
    );
  }
}
