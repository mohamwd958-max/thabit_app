import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

/// Status (24 h) lives in public.msg_status; its pictures go to the messenger bucket under this folder.
const kStatusFolder = '99317ad931e463d8efbabe868cd95465';
const kAdminAuthor = 'Thabit';

String randTag() {
  final r = math.Random();
  return List.generate(6, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[r.nextInt(36)]).join();
}

String publicUrl(String path) => '$sbUrl/storage/v1/object/public/messenger/${path.split('/').map(Uri.encodeComponent).join('/')}';

const _bgs = [Color(0xFF174D3C), Color(0xFF1E3A5F), Color(0xFF5B2A4A), Color(0xFF6B4A1E), Color(0xFF3B2F63), Color(0xFF2A2A2E)];

Color bgOf(dynamic i) => _bgs[(int.tryParse('$i') ?? 0).abs() % _bgs.length];

/// Round avatar: picture when the student set one, otherwise the first letter.
class Avatar extends StatelessWidget {
  final String name;
  final String? path;
  final double r;
  final Color? ring;
  const Avatar(this.name, {super.key, this.path, this.r = 22, this.ring});
  @override
  Widget build(BuildContext context) {
    final has = path != null && path!.isNotEmpty;
    final c = CircleAvatar(
      radius: r,
      backgroundColor: const Color(0x1FFFFFFF),
      backgroundImage: has ? (path!.startsWith('data:') ? MemoryImage(base64Decode(path!.substring(path!.indexOf(',') + 1))) as ImageProvider : NetworkImage(publicUrl(path!))) : null,
      child: has ? null : Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: r * .8)),
    );
    if (ring == null) return c;
    return Container(padding: const EdgeInsets.all(2.5), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring!, width: 2.5)), child: c);
  }
}

/// Row at the top of the messenger: my status + the students who posted one.
class StatusStrip extends StatelessWidget {
  final List<Map<String, dynamic>> items; // active only
  final Map<String, Map<String, dynamic>> profiles;
  final VoidCallback onAdd;
  final void Function(String author) onOpen;
  const StatusStrip({super.key, required this.items, required this.profiles, required this.onAdd, required this.onOpen});
  @override
  Widget build(BuildContext context) {
    final authors = <String>[];
    for (final s in items) {
      final a = ss(s['author']);
      if (a != kAdminAuthor && !authors.contains(a)) authors.add(a);
    }
    final mine = items.any((s) => ss(s['author']) == kAdminAuthor);
    Widget one(String label, Widget av, VoidCallback f) => GestureDetector(onTap: f, child: Padding(padding: const EdgeInsets.only(right: 14), child: Column(mainAxisSize: MainAxisSize.min, children: [av, const SizedBox(height: 4), SizedBox(width: 62, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: kInk2, fontSize: 11)))])));
    return SizedBox(
      height: 92,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(2, 6, 2, 2), children: [
          one(
            'حالتي',
            Stack(clipBehavior: Clip.none, children: [
              Avatar('أنا', r: 26, ring: mine ? kAc : kGbd),
              Positioned(right: -2, bottom: -2, child: GestureDetector(onTap: onAdd, child: Container(width: 22, height: 22, decoration: const BoxDecoration(color: kAc, shape: BoxShape.circle), child: const Icon(Icons.add, size: 16, color: Colors.black)))),
            ]),
            mine ? () => onOpen(kAdminAuthor) : onAdd,
          ),
          for (final a in authors) one(ss(profiles[a]?['nickname']).isEmpty ? a : ss(profiles[a]!['nickname']), Avatar(a, path: ss(profiles[a]?['avatar_path']), r: 26, ring: kAc), () => onOpen(a)),
        ]),
      ),
    );
  }
}

class StatusViewer extends StatefulWidget {
  final String author;
  final List<Map<String, dynamic>> items;
  final bool mine;
  const StatusViewer({super.key, required this.author, required this.items, required this.mine});
  @override
  State<StatusViewer> createState() => _StatusViewerState();
}

class _StatusViewerState extends State<StatusViewer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..addStatusListener((s) { if (s == AnimationStatus.completed) _next(); });
  int _i = 0;
  late List<Map<String, dynamic>> _it = List.of(widget.items);

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (i < 0) i = 0;
    if (i >= _it.length) return Navigator.pop(context);
    setState(() => _i = i);
    _c.forward(from: 0);
  }

  void _next() => _go(_i + 1);

  Future<void> _del() async {
    _c.stop();
    final s = _it[_i];
    try {
      await Adm.delete('msg_status?id=eq.${s['id']}');
      _it.removeAt(_i);
      if (_it.isEmpty) return Navigator.pop(context, true);
      _go(_i.clamp(0, _it.length - 1));
    } catch (e) {
      _c.forward();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _it[_i], img = ss(s['kind']) == 'image';
    return Scaffold(
      backgroundColor: img ? Colors.black : bgOf(s['bg']),
      body: SafeArea(
        child: GestureDetector(
          onTapUp: (d) => d.localPosition.dx < MediaQuery.of(context).size.width / 3 ? _go(_i - 1) : _next(),
          onLongPressStart: (_) => _c.stop(),
          onLongPressEnd: (_) => _c.forward(),
          onVerticalDragEnd: (d) { if ((d.primaryVelocity ?? 0) > 200) Navigator.pop(context); },
          behavior: HitTestBehavior.opaque,
          child: Stack(children: [
            Positioned.fill(child: img && ss(s['media_path']).isNotEmpty ? InteractiveViewer(child: Center(child: Image.network(publicUrl(ss(s['media_path'])), fit: BoxFit.contain))) : Center(child: Padding(padding: const EdgeInsets.all(28), child: Text(ss(s['body']), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, height: 1.5))))),
            if (img && ss(s['body']).isNotEmpty) Positioned(left: 0, right: 0, bottom: 30, child: Container(color: const Color(0x88000000), padding: const EdgeInsets.all(12), child: Text(ss(s['body']), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15)))),
            Positioned(
              top: 8,
              left: 10,
              right: 10,
              child: Column(children: [
                Row(children: [
                  for (var k = 0; k < _it.length; k++)
                    Expanded(child: Container(height: 3, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: const Color(0x55FFFFFF), borderRadius: BorderRadius.circular(2)), child: k < _i ? Container(color: Colors.white) : (k == _i ? AnimatedBuilder(animation: _c, builder: (_, __) => FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: _c.value, child: Container(color: Colors.white))) : null))),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Text(widget.mine ? 'حالتي' : widget.author, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  Text(_ago(ss(s['created_at'])), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  const Spacer(),
                  if (widget.mine) IconButton(onPressed: _del, icon: const Icon(Icons.delete_outline, color: Colors.white)),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  String _ago(String v) {
    final d = DateTime.now().difference(DateTime.tryParse(v)?.toLocal() ?? DateTime.now());
    return d.inMinutes < 1 ? 'دلوقتي' : (d.inHours < 1 ? 'من ${d.inMinutes} دقيقة' : 'من ${d.inHours} ساعة');
  }
}

/// New status: text on a colour, or a picture (gallery / camera) with a caption. Gone after 24 hours.
class StatusComposer extends StatefulWidget {
  const StatusComposer({super.key});
  @override
  State<StatusComposer> createState() => _StatusComposerState();
}

class _StatusComposerState extends State<StatusComposer> {
  final _t = TextEditingController();
  int _bg = 0;
  File? _img;
  bool _busy = false;

  Future<void> _pick(ImageSource s) async {
    try {
      final x = await ImagePicker().pickImage(source: s, imageQuality: 82, maxWidth: 1600);
      if (x != null) setState(() => _img = File(x.path));
    } catch (e) {
      _toast('$e');
    }
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _post() async {
    if (_busy) return;
    if (_img == null && _t.text.trim().isEmpty) return _toast('اكتب حاجة أو اختار صورة.');
    setState(() => _busy = true);
    try {
      String? path;
      if (_img != null) {
        path = '$kStatusFolder/${DateTime.now().millisecondsSinceEpoch}-${randTag()}.jpg';
        final r = await http.post(Uri.parse('$sbUrl/storage/v1/object/messenger/$path'), headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': 'image/jpeg', 'x-upsert': 'false'}, body: await _img!.readAsBytes());
        if (r.statusCode >= 300) throw Exception('الرفع فشل (${r.statusCode})');
      }
      await Adm.post('msg_status', {'author': kAdminAuthor, 'kind': _img != null ? 'image' : 'text', 'body': _t.text.trim().isEmpty ? null : _t.text.trim(), 'media_path': path, 'bg': '$_bg'});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _toast('$e');
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _img != null ? Colors.black : bgOf(_bg),
      appBar: AppBar(backgroundColor: Colors.transparent, foregroundColor: Colors.white, elevation: 0, title: const Text('حالة جديدة (24 ساعة)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
      body: Column(children: [
        Expanded(
          child: _img != null
              ? Stack(children: [Positioned.fill(child: Image.file(_img!, fit: BoxFit.contain)), Positioned(top: 4, right: 8, child: IconButton(onPressed: () => setState(() => _img = null), icon: const Icon(Icons.close, color: Colors.white)))])
              : Center(child: Padding(padding: const EdgeInsets.all(24), child: TextField(controller: _t, maxLines: null, textAlign: TextAlign.center, autofocus: true, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800), decoration: const InputDecoration(border: InputBorder.none, hintText: 'اكتب حالتك…', hintStyle: TextStyle(color: Colors.white54))))),
        ),
        if (_img != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: TextField(controller: _t, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(hintText: 'تعليق (اختياري)', hintStyle: TextStyle(color: Colors.white54)))),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(children: [
              IconButton(onPressed: () => _pick(ImageSource.gallery), icon: const Icon(Icons.image_outlined, color: Colors.white)),
              IconButton(onPressed: () => _pick(ImageSource.camera), icon: const Icon(Icons.photo_camera_outlined, color: Colors.white)),
              if (_img == null) ...[for (var i = 0; i < _bgs.length; i++) GestureDetector(onTap: () => setState(() => _bg = i), child: Container(width: 24, height: 24, margin: const EdgeInsets.symmetric(horizontal: 4), decoration: BoxDecoration(color: _bgs[i], shape: BoxShape.circle, border: Border.all(color: _bg == i ? Colors.white : Colors.white24, width: 2))))],
              const Spacer(),
              GestureDetector(onTap: _post, child: Container(width: 48, height: 48, decoration: const BoxDecoration(color: kAc, shape: BoxShape.circle), child: _busy ? const Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black)) : const Icon(Icons.send_rounded, color: Colors.black))),
            ]),
          ),
        ),
      ]),
    );
  }
}
