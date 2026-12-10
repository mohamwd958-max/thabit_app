import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

String _mediaUrl(Map m) {
  final p = ss(m['media_path']);
  if (p.isEmpty) return '';
  return '$sbUrl/storage/v1/object/public/${ss(m['media_bucket']).isEmpty ? 'messenger' : m['media_bucket']}/${p.split('/').map(Uri.encodeComponent).join('/')}';
}

DateTime _t(dynamic v) => (DateTime.tryParse('$v') ?? DateTime.now()).toLocal();
String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _prev(Map m) {
  final k = ss(m['kind']);
  if (k == 'audio') return 'رسالة صوتية';
  if (k == 'image') return 'صورة';
  if (k == 'file') return 'ملف';
  return ss(m['body']);
}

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
        final x = (un(b) > 0 ? 1 : 0) - (un(a) > 0 ? 1 : 0);
        if (x != 0) return x;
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
              await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(name: n, id: ids[n])));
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
                  Text((by[n] ?? []).isEmpty ? 'مفيش رسايل' : '${by[n]!.last['sender'] == 'trainer' ? 'أنت: ' : ''}${_prev(by[n]!.last)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk2, fontSize: 12.5)),
                ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (last(n).isNotEmpty) Text(_hhmm(_t(last(n))), style: const TextStyle(color: kInk2, fontSize: 11)),
                  if (un(n) > 0) Container(margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: kAc, borderRadius: BorderRadius.circular(99)), child: Text('${un(n)}', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 11))),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }
}

class ChatPage extends StatefulWidget {
  final String name;
  final String? id;
  const ChatPage({super.key, required this.name, this.id});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  List<Map<String, dynamic>> _msgs = [];
  Map<String, Map<String, dynamic>> _mk = {};
  bool _loaded = false, _sending = false;
  String _quote = '', _editing = '';
  final _c = TextEditingController(), _sc = ScrollController();
  Timer? _tm;
  int _lastN = -1;
  final _rec = AudioRecorder();
  bool _recording = false;
  int _recS = 0;
  Timer? _recT;
  String? _recPath;
  String? _folder;

  String get _q => 'trainee_messages?trainee=eq.${Uri.encodeComponent(widget.name)}';

  @override
  void initState() {
    super.initState();
    _pull();
    _tm = Timer.periodic(const Duration(seconds: 4), (_) => _pull());
  }

  @override
  void dispose() {
    _tm?.cancel();
    _recT?.cancel();
    _rec.dispose();
    _c.dispose();
    _sc.dispose();
    super.dispose();
  }

  Future<void> _pull() async {
    try {
      final m = await Adm.all('$_q&select=*&order=id.asc');
      final mk = <String, Map<String, dynamic>>{};
      if (widget.id != null) {
        try {
          final r = await Adm.rpc('admin_msg_marks', {'p_trainee_id': widget.id});
          for (final x in ((r is Map ? r['marks'] : null) as List? ?? [])) {
            final o = mk.putIfAbsent('${x['message_id']}', () => {});
            final k = ss(x['kind']);
            if (k == 'del_all') {
              o['all'] = true;
            } else if (k == 'del_me') {
              o['me'] = true;
            } else if (k == 'react') {
              o[x['side'] == 'trainer' ? 'rr' : 'rt'] = ss(x['emoji']);
            } else if (k == 'edit') {
              o['ed'] = ss(x['body']);
            }
          }
        } catch (_) {}
      }
      if (m.any((e) => e['sender'] == 'trainee' && e['read_at'] == null)) {
        Adm.patch('$_q&sender=eq.trainee&read_at=is.null', {'read_at': DateTime.now().toUtc().toIso8601String()}).catchError((_) {});
      }
      if (!mounted) return;
      final grew = m.length != _lastN;
      setState(() {
        _msgs = m;
        _mk = mk;
        _loaded = true;
        _lastN = m.length;
      });
      if (grew) WidgetsBinding.instance.addPostFrameCallback((_) => _sc.hasClients ? _sc.jumpTo(_sc.position.maxScrollExtent) : null);
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _send() async {
    final v = _c.text.trim();
    if (v.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      if (_editing.isNotEmpty && widget.id != null) {
        await Adm.rpc('admin_msg_mark', {'p_trainee_id': widget.id, 'p_message_id': _editing, 'p_kind': 'edit', 'p_emoji': null, 'p_text': v});
      } else {
        final link = RegExp(r'^(https?://|www\.)\S+$', caseSensitive: false).hasMatch(v);
        await Adm.post('trainee_messages', {'trainee': widget.name, 'sender': 'trainer', 'kind': link ? 'link' : 'text', 'body': v, 'quote': _quote.isEmpty ? null : (_quote.length > 500 ? _quote.substring(0, 500) : _quote)});
      }
      _c.clear();
      _quote = '';
      _editing = '';
      await _pull();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ما اتبعتش: $e')));
    }
    if (mounted) setState(() => _sending = false);
  }

  String _mime(String ext) => const {'pdf': 'application/pdf', 'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp', 'gif': 'image/gif', 'm4a': 'audio/mp4', 'mp3': 'audio/mpeg', 'doc': 'application/msword', 'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'xls': 'application/vnd.ms-excel', 'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'txt': 'text/plain'}[ext.toLowerCase()] ?? 'application/octet-stream';

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  /// Uploads a file to storage bucket messenger/<student folder>/ and posts the message row (same as the website).
  Future<void> _sendMedia(String kind, File f, String ext, {int dur = 0, String? name}) async {
    if (widget.id == null) return _toast('الطالب ده ملوش ملف، مينفعش أبعت له ملفات.');
    final size = await f.length();
    if (size > 50 * 1024 * 1024) return _toast('الملف كبير (أقصى حاجة 50 ميجا)');
    setState(() => _sending = true);
    try {
      _folder ??= await Adm.rpc('admin_msg_folder', {'p_trainee_id': widget.id}) as String?;
      if (_folder == null || _folder!.length != 32) throw Exception('مفيش فولدر للطالب');
      final path = '$_folder/${DateTime.now().millisecondsSinceEpoch}-${(DateTime.now().microsecond * 7919).toRadixString(36)}.$ext';
      final r = await http.post(Uri.parse('$sbUrl/storage/v1/object/messenger/$path'), headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': _mime(ext), 'x-upsert': 'false'}, body: await f.readAsBytes());
      if (r.statusCode >= 300) throw Exception('الرفع فشل (${r.statusCode})');
      await Adm.post('trainee_messages', {'trainee': widget.name, 'sender': 'trainer', 'kind': kind, 'body': kind == 'file' ? (name ?? 'file.$ext') : null, 'media_bucket': 'messenger', 'media_path': path, 'duration_s': kind == 'audio' ? dur : null, 'quote': _quote.isEmpty ? null : (_quote.length > 500 ? _quote.substring(0, 500) : _quote)});
      _quote = '';
      await _pull();
    } catch (e) {
      _toast('ما اتبعتش: $e');
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _pick(bool image) async {
    final r = await FilePicker.platform.pickFiles(type: image ? FileType.image : FileType.any, allowMultiple: false);
    final x = r?.files.single;
    if (x == null || x.path == null) return;
    final ext = (x.extension ?? '').toLowerCase();
    await _sendMedia(image ? 'image' : 'file', File(x.path!), ext.isEmpty ? (image ? 'jpg' : 'bin') : ext, name: x.name);
  }

  void _attach() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.image_outlined, color: Th.cream), title: const Text('صورة', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _pick(true); }),
          ListTile(leading: const Icon(Icons.picture_as_pdf_outlined, color: Th.cream), title: const Text('PDF أو ملف', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _pick(false); }),
        ]),
      ),
    );
  }

  Future<void> _recStart() async {
    try {
      if (!await _rec.hasPermission()) return _toast('اسمح للمايك عشان تسجّل');
      final dir = await getTemporaryDirectory();
      _recPath = '${dir.path}/vn-${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 22050, numChannels: 1), path: _recPath!);
      setState(() {
        _recording = true;
        _recS = 0;
      });
      _recT = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _recS++));
    } catch (e) {
      _toast('التسجيل ما بدأش: $e');
    }
  }

  Future<void> _recStop(bool send) async {
    _recT?.cancel();
    final dur = _recS;
    String? p;
    try {
      p = await _rec.stop();
    } catch (_) {}
    setState(() => _recording = false);
    if (!send || p == null) {
      if (p != null) File(p).delete().catchError((_) => File(p!));
      return;
    }
    if (dur < 1) return _toast('التسجيل قصير أوي');
    await _sendMedia('audio', File(p), 'm4a', dur: dur);
    File(p).delete().catchError((_) => File(p!));
  }

  Future<void> _mark(Map m, String kind, [String? emoji]) async {
    if (widget.id == null) return;
    try {
      await Adm.rpc('admin_msg_mark', {'p_trainee_id': widget.id, 'p_message_id': '${m['id']}', 'p_kind': kind, 'p_emoji': emoji, 'p_text': null});
      await _pull();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _actions(Map<String, dynamic> m) {
    final mine = m['sender'] == 'trainer', text = ss(m['kind']) == 'text' || ss(m['kind']).isEmpty;
    final cur = ss(_mk['${m['id']}']?['rr']);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
            child: Wrap(spacing: 6, children: [for (final e in ['👍', '❤️', '😂', '🙏', '🔥', '✅']) GestureDetector(onTap: () { Navigator.pop(c); _mark(m, cur == e ? 'unreact' : 'react', cur == e ? null : e); }, child: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(shape: BoxShape.circle, color: cur == e ? kAc.withOpacity(.25) : const Color(0x14FFFFFF)), child: Text(e, style: const TextStyle(fontSize: 22))))]),
          ),
          ListTile(leading: const Icon(Icons.reply, color: Th.cream), title: const Text('رد', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); setState(() { _quote = _prev(m); _editing = ''; }); }),
          ListTile(leading: const Icon(Icons.copy, color: Th.cream), title: const Text('نسخ', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); Clipboard.setData(ClipboardData(text: _prev(m))); }),
          if (mine && text) ListTile(leading: const Icon(Icons.edit_outlined, color: Th.cream), title: const Text('تعديل', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); setState(() { _editing = '${m['id']}'; _c.text = ss(_mk['${m['id']}']?['ed']).isEmpty ? ss(m['body']) : ss(_mk['${m['id']}']!['ed']); _quote = ''; }); }),
          ListTile(leading: const Icon(Icons.delete_outline, color: Color(0xFFF87171)), title: const Text('مسح عندي', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _mark(m, 'del_me'); }),
          if (mine) ListTile(leading: const Icon(Icons.delete_forever_outlined, color: Color(0xFFF87171)), title: const Text('مسح للكل', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _mark(m, 'del_all'); }),
        ]),
      ),
    );
  }

  Widget _bubble(Map<String, dynamic> m) {
    final mk = _mk['${m['id']}'] ?? {}, mine = m['sender'] == 'trainer', k = ss(m['kind']);
    final deleted = mk['all'] == true;
    Widget body;
    if (deleted) {
      body = const Text('الرسالة دي اتمسحت', style: TextStyle(color: kInk2, fontStyle: FontStyle.italic, fontSize: 13));
    } else if (k == 'audio') {
      body = _Voice(url: _mediaUrl(m), dur: nn(m['duration_s']).toInt());
    } else if (k == 'image') {
      final u = _mediaUrl(m);
      body = u.isEmpty ? const Text('صورة', style: TextStyle(color: Th.cream)) : GestureDetector(onTap: () => showDialog<void>(context: context, builder: (_) => Dialog(backgroundColor: Colors.black, child: InteractiveViewer(child: Image.network(u)))), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(u, width: 220, fit: BoxFit.cover, loadingBuilder: (c, w, p) => p == null ? w : const SizedBox(width: 220, height: 120, child: Center(child: CircularProgressIndicator(strokeWidth: 2))), errorBuilder: (_, __, ___) => const Text('الصورة ما اتحمّلتش', style: TextStyle(color: kInk2)))));
    } else if (k == 'file') {
      body = GestureDetector(
        onTap: () => launchUrl(Uri.parse(_mediaUrl(m)), mode: LaunchMode.externalApplication),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.insert_drive_file_outlined, color: Th.cream, size: 22),
          const SizedBox(width: 8),
          Flexible(child: Text(ss(m['body']).isEmpty ? 'ملف' : ss(m['body']), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Th.cream, fontSize: 14, decoration: TextDecoration.underline))),
        ]),
      );
    } else {
      body = SelectableText(ss(mk['ed']).isNotEmpty ? ss(mk['ed']) : ss(m['body']), style: const TextStyle(color: Th.cream, fontSize: 14.5, height: 1.45));
    }
    final dots = mine ? Text(m['read_at'] != null ? '✓✓' : '✓✓', style: TextStyle(color: m['read_at'] != null ? kAc : kInk2, fontSize: 11, fontWeight: FontWeight.w800)) : null;
    return GestureDetector(
      onLongPress: deleted ? null : () => _actions(m),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          decoration: BoxDecoration(color: mine ? const Color(0x3334D399) : const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!deleted && ss(m['quote']).isNotEmpty) Container(margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(8)), child: Text(ss(m['quote']), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk2, fontSize: 12))),
            body,
            const SizedBox(height: 3),
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (!deleted && ss(mk['ed']).isNotEmpty) const Padding(padding: EdgeInsets.only(right: 6), child: Text('معدّلة', style: TextStyle(color: kInk2, fontSize: 10.5))),
              if (ss(mk['rt']).isNotEmpty) Text(ss(mk['rt']), style: const TextStyle(fontSize: 13)),
              if (ss(mk['rr']).isNotEmpty) Text(ss(mk['rr']), style: const TextStyle(fontSize: 13)),
              const SizedBox(width: 4),
              Text(_hhmm(_t(m['created_at'])), style: const TextStyle(color: kInk2, fontSize: 10.5)),
              if (dots != null) ...[const SizedBox(width: 5), dots],
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vis = _msgs.where((m) => _mk['${m['id']}']?['me'] != true).toList();
    final kids = <Widget>[];
    String d0 = '';
    for (final m in vis) {
      final d = _day(_t(m['created_at']));
      if (d != d0) {
        d0 = d;
        kids.add(Center(child: Container(margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3), decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(99)), child: Text(d, style: const TextStyle(color: kInk2, fontSize: 11)))));
      }
      kids.add(_bubble(m));
    }
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Th.cream, title: Text(widget.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
      body: Column(children: [
        Expanded(child: !_loaded ? const Center(child: CircularProgressIndicator(color: kAc)) : (kids.isEmpty ? const Center(child: Text('مفيش رسايل لسه', style: TextStyle(color: kInk2))) : ListView(controller: _sc, padding: const EdgeInsets.fromLTRB(14, 6, 14, 10), children: kids))),
        if (_quote.isNotEmpty || _editing.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            color: const Color(0x14FFFFFF),
            child: Row(children: [
              Icon(_editing.isNotEmpty ? Icons.edit_outlined : Icons.reply, size: 16, color: kInk2),
              const SizedBox(width: 8),
              Expanded(child: Text(_editing.isNotEmpty ? 'بتعدّل الرسالة' : _quote, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk2, fontSize: 12.5))),
              GestureDetector(onTap: () => setState(() { _quote = ''; if (_editing.isNotEmpty) { _editing = ''; _c.clear(); } }), child: const Icon(Icons.close, size: 18, color: kInk2)),
            ]),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
            child: _recording
                ? Row(children: [
                    GestureDetector(onTap: () => _recStop(false), child: const Icon(Icons.delete_outline, color: Color(0xFFF87171), size: 26)),
                    const SizedBox(width: 12),
                    Container(width: 10, height: 10, decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Expanded(child: Text('بسجّل… ${_recS ~/ 60}:${(_recS % 60).toString().padLeft(2, '0')}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700))),
                    GestureDetector(onTap: () => _recStop(true), child: Container(width: 44, height: 44, decoration: const BoxDecoration(color: kAc, shape: BoxShape.circle), child: const Icon(Icons.send_rounded, color: Colors.black, size: 20))),
                  ])
                : Row(children: [
                    GestureDetector(onTap: _sending ? null : _attach, child: const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.attach_file, color: Th.cream, size: 24))),
                    Expanded(child: TextField(controller: _c, minLines: 1, maxLines: 5, onChanged: (_) => setState(() {}), style: const TextStyle(color: Th.cream), decoration: InputDecoration(hintText: 'اكتب رسالة…', hintStyle: const TextStyle(color: kInk2), isDense: true, filled: true, fillColor: const Color(0x0DFFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: kGbd)), contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10)))),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _sending ? null : (_c.text.trim().isEmpty ? _recStart : _send),
                      child: Container(width: 44, height: 44, decoration: const BoxDecoration(color: kAc, shape: BoxShape.circle), child: _sending ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black)) : Icon(_c.text.trim().isEmpty ? Icons.mic : Icons.send_rounded, color: Colors.black, size: 22)),
                    ),
                  ]),
          ),
        ),
      ]),
    );
  }
}

class _Voice extends StatefulWidget {
  final String url;
  final int dur;
  const _Voice({required this.url, required this.dur});
  @override
  State<_Voice> createState() => _VoiceState();
}

class _VoiceState extends State<_Voice> {
  final _p = AudioPlayer();
  bool _play = false;
  Duration _pos = Duration.zero, _len = Duration.zero;
  double _rate = 1;

  @override
  void initState() {
    super.initState();
    _len = Duration(seconds: widget.dur);
    _p.onPositionChanged.listen((d) => mounted ? setState(() => _pos = d) : null);
    _p.onDurationChanged.listen((d) => mounted && d.inMilliseconds > 0 ? setState(() => _len = d) : null);
    _p.onPlayerComplete.listen((_) => mounted ? setState(() { _play = false; _pos = Duration.zero; }) : null);
  }

  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }

  String _f(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> _toggle() async {
    if (widget.url.isEmpty) return;
    if (_play) {
      await _p.pause();
      setState(() => _play = false);
    } else {
      await _p.setPlaybackRate(_rate);
      await _p.play(UrlSource(widget.url));
      setState(() => _play = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tot = _len.inMilliseconds <= 0 ? 1 : _len.inMilliseconds;
    return SizedBox(
      width: 220,
      child: Row(children: [
        GestureDetector(onTap: _toggle, child: Container(width: 36, height: 36, decoration: const BoxDecoration(color: kAc, shape: BoxShape.circle), child: Icon(_play ? Icons.pause : Icons.play_arrow, color: Colors.black))),
        Expanded(child: SliderTheme(data: SliderTheme.of(context).copyWith(trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6), activeTrackColor: kAc, inactiveTrackColor: kGbd, thumbColor: kAc), child: Slider(value: (_pos.inMilliseconds / tot).clamp(0.0, 1.0), onChanged: (v) => _p.seek(Duration(milliseconds: (v * tot).round()))))),
        GestureDetector(onTap: () { _rate = _rate == 1 ? 1.5 : (_rate == 1.5 ? 2 : 1); _p.setPlaybackRate(_rate); setState(() {}); }, child: Text('${_play ? _f(_pos) : _f(_len)}\n${_rate}x', textAlign: TextAlign.center, style: const TextStyle(color: kInk2, fontSize: 10.5, height: 1.2))),
      ]),
    );
  }
}
