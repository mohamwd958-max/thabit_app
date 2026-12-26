import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../theme.dart';
import 'adm.dart';
import 'status.dart' show randTag;
import 'ui.dart';
import 'upload_voices_page.dart' show Recorder;

const _kinds = [
  ('voice', '🎙 صوت'),
  ('photo', '🖼 صورة'),
  ('video', '🎬 فيديو'),
  ('text', '✍ كتابة'),
  ('link', '🔗 لينك'),
  ('file', '📎 ملف'),
];

String anchorUrl(Map a) => '$sbUrl/storage/v1/object/public/${a['bucket']}/${a['path']}';

String _mime(String ext) => const {
      'm4a': 'audio/mp4', 'mp3': 'audio/mpeg', 'aac': 'audio/aac', 'wav': 'audio/wav', 'ogg': 'audio/ogg',
      'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp',
      'mp4': 'video/mp4', 'mov': 'video/quicktime', 'webm': 'video/webm', 'pdf': 'application/pdf',
    }[ext.toLowerCase()] ??
    'application/octet-stream';

/// Adds an Anchor on [day] for a trainee: voice (record), photo, video, text, link or any file. Returns true when saved.
Future<bool> addAnchorFlow(BuildContext context, {required String tid, required String day}) async {
  String kind = 'voice';
  final title = TextEditingController(), body = TextEditingController();
  bool visible = true;
  String? recPath, pickPath, pickName;
  int recSecs = 0;
  Widget chip(StateSetter setS, String k, String l) => ChoiceChip(label: Text(l), selected: kind == k, selectedColor: kAc, backgroundColor: Colors.transparent, side: const BorderSide(color: kGbd), labelStyle: TextStyle(color: kind == k ? Colors.black : Th.cream, fontWeight: FontWeight.w700), onSelected: (_) => setS(() { kind = k; pickPath = null; pickName = null; }));
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF141416),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (c) => StatefulBuilder(
      builder: (c, setS) {
        bool ready() => switch (kind) { 'voice' => recPath != null, 'text' => body.text.trim().isNotEmpty, 'link' => body.text.trim().isNotEmpty, _ => pickPath != null };
        return Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.of(c).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('أنكر جديد · $day', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 6, children: [for (final k in _kinds) chip(setS, k.$1, k.$2)]),
              const SizedBox(height: 12),
              if (kind == 'voice') ...[
                Recorder(onConfirm: (p, s) => setS(() { recPath = p; recSecs = s; }), confirmLabel: 'تمام'),
                if (recPath != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('تسجيل جاهز ($recSecs ث) ✓', style: const TextStyle(color: kAc))),
                OutlinedButton.icon(onPressed: () async { final r = await FilePicker.platform.pickFiles(type: FileType.audio); if (r != null && r.files.single.path != null) setS(() { recPath = r.files.single.path; recSecs = 0; }); }, icon: const Icon(Icons.upload_file, size: 18), label: const Text('أو ارفع ملف صوت')),
              ] else if (kind == 'photo') ...[
                Wrap(spacing: 8, children: [
                  OutlinedButton.icon(onPressed: () async { final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85); if (x != null) setS(() { pickPath = x.path; pickName = x.name; }); }, icon: const Icon(Icons.photo_library_outlined, size: 18), label: const Text('من المعرض')),
                  OutlinedButton.icon(onPressed: () async { final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 85); if (x != null) setS(() { pickPath = x.path; pickName = x.name; }); }, icon: const Icon(Icons.photo_camera_outlined, size: 18), label: const Text('كاميرا')),
                ]),
              ] else if (kind == 'video') ...[
                Wrap(spacing: 8, children: [
                  OutlinedButton.icon(onPressed: () async { final x = await ImagePicker().pickVideo(source: ImageSource.gallery); if (x != null) setS(() { pickPath = x.path; pickName = x.name; }); }, icon: const Icon(Icons.video_library_outlined, size: 18), label: const Text('من المعرض')),
                  OutlinedButton.icon(onPressed: () async { final x = await ImagePicker().pickVideo(source: ImageSource.camera); if (x != null) setS(() { pickPath = x.path; pickName = x.name; }); }, icon: const Icon(Icons.videocam_outlined, size: 18), label: const Text('صوّر')),
                ]),
              ] else if (kind == 'file') ...[
                OutlinedButton.icon(onPressed: () async { final r = await FilePicker.platform.pickFiles(); if (r != null && r.files.single.path != null) setS(() { pickPath = r.files.single.path; pickName = r.files.single.name; }); }, icon: const Icon(Icons.attach_file, size: 18), label: const Text('اختار ملف')),
              ] else if (kind == 'text') ...[
                TextField(controller: body, minLines: 3, maxLines: 10, onChanged: (_) => setS(() {}), style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'اكتب الأنكر…', hintStyle: TextStyle(color: kInk2), border: OutlineInputBorder(borderSide: BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: kGbd)))),
              ] else ...[
                TextField(controller: body, keyboardType: TextInputType.url, onChanged: (_) => setS(() {}), style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'https://…', hintStyle: TextStyle(color: kInk2), border: OutlineInputBorder(borderSide: BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: kGbd)))),
              ],
              if (pickPath != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('جاهز ✓ ${pickName ?? ''}', style: const TextStyle(color: kAc))),
              const SizedBox(height: 12),
              TextField(controller: title, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(isDense: true, hintText: 'اسم/تفاصيل (اختياري)', hintStyle: TextStyle(color: kInk2), border: OutlineInputBorder(borderSide: BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: kGbd)))),
              const SizedBox(height: 8),
              CheckboxListTile(contentPadding: EdgeInsets.zero, activeColor: kAc, controlAffinity: ListTileControlAffinity.leading, value: visible, onChanged: (v) => setS(() => visible = v == true), title: const Text('يظهر للطالب', style: TextStyle(color: Th.cream, fontSize: 13))),
              const SizedBox(height: 10),
              FilledButton(onPressed: ready() ? () => Navigator.pop(c, true) : null, child: const Text('حفظ')),
            ]),
          ),
        );
      },
    ),
  );
  if (saved != true) return false;
  try {
    String? path;
    final media = !(kind == 'text' || kind == 'link');
    if (media) {
      final src = kind == 'voice' ? recPath! : pickPath!;
      var ext = src.contains('.') ? src.split('.').last.toLowerCase() : (kind == 'voice' ? 'm4a' : kind == 'photo' ? 'jpg' : kind == 'video' ? 'mp4' : 'bin');
      if (ext.length > 5) ext = 'bin';
      path = '$tid/${DateTime.now().millisecondsSinceEpoch}-${randTag()}.$ext';
      final r = await http.post(Uri.parse('$sbUrl/storage/v1/object/anchors/$path'), headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': _mime(ext), 'x-upsert': 'false'}, body: await File(src).readAsBytes());
      if (r.statusCode >= 300) throw Exception('الرفع فشل (${r.statusCode})');
    }
    await Adm.post('session_anchors', {
      'trainee_id': tid, 'day': day, 'kind': kind, 'bucket': media ? 'anchors' : null, 'path': path,
      'title': title.text.trim(), 'body': media ? null : body.text.trim(), 'visible_to_trainee': visible, 'created_by': 'admin',
    });
    return true;
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    return false;
  }
}

/// One anchor, viewable right where it is: plays audio, shows photos, opens video/files/links, reads text.
class AnchorView extends StatefulWidget {
  final Map a;
  final List<Widget> extra;
  const AnchorView({super.key, required this.a, this.extra = const []});
  @override
  State<AnchorView> createState() => _AnchorViewState();
}

class _AnchorViewState extends State<AnchorView> {
  ja.AudioPlayer? _p;
  bool _playing = false;

  @override
  void dispose() {
    _p?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      _p ??= ja.AudioPlayer()..playerStateStream.listen((s) { if (mounted) setState(() => _playing = s.playing && s.processingState != ja.ProcessingState.completed); if (s.processingState == ja.ProcessingState.completed) { _p?.seek(Duration.zero); _p?.pause(); } });
      if (_p!.audioSource == null) await _p!.setUrl(anchorUrl(widget.a));
      _playing ? await _p!.pause() : await _p!.play();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('مش قادر أشغّل: $e')));
    }
  }

  Future<void> _open(String u) async {
    try {
      await launchUrl(Uri.parse(u.startsWith('http') ? u : 'https://$u'), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.a, k = '${a['kind']}', t = ss(a['title']);
    final icon = switch (k) { 'voice' => Icons.mic, 'photo' => Icons.image, 'video' => Icons.videocam, 'text' => Icons.notes, 'link' => Icons.link, _ => Icons.attach_file };
    final label = t.isNotEmpty ? t : switch (k) { 'voice' => 'تسجيل صوتي', 'photo' => 'صورة', 'video' => 'فيديو', 'text' => 'كتابة', 'link' => 'لينك', _ => 'ملف' };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(border: Border.all(color: kGbd), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (k == 'voice') GestureDetector(onTap: _toggle, child: CircleAvatar(radius: 15, backgroundColor: kAc, child: Icon(_playing ? Icons.pause : Icons.play_arrow, size: 18, color: Colors.black))) else Icon(icon, size: 16, color: kAc),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700, fontSize: 13.5))),
          if (a['visible_to_trainee'] == true) const Icon(Icons.visibility, size: 14, color: kInk2),
          if (a['created_by'] == 'trainee') Container(margin: const EdgeInsetsDirectional.only(start: 6), padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(border: Border.all(color: const Color(0xFFF59E0B)), borderRadius: BorderRadius.circular(99)), child: const Text('من الطالب', style: TextStyle(color: Color(0xFFF59E0B), fontSize: 10.5))),
        ]),
        if (k == 'photo') Padding(padding: const EdgeInsets.only(top: 8), child: GestureDetector(onTap: () => showDialog(context: context, builder: (d) => Dialog(backgroundColor: Colors.black, insetPadding: EdgeInsets.zero, child: InteractiveViewer(child: Image.network(anchorUrl(a))))), child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(anchorUrl(a), height: 150, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())))),
        if (k == 'video' || k == 'file') Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton.icon(onPressed: () => _open(anchorUrl(a)), icon: Icon(k == 'video' ? Icons.play_circle_outline : Icons.open_in_new, size: 18), label: Text(k == 'video' ? 'شغّل الفيديو' : 'افتح الملف'))),
        if (k == 'text') Padding(padding: const EdgeInsets.only(top: 6), child: SelectableText(ss(a['body']), textDirection: TextDirection.rtl, style: const TextStyle(color: Th.cream, fontSize: 13.5, height: 1.5))),
        if (k == 'link') Padding(padding: const EdgeInsets.only(top: 6), child: GestureDetector(onTap: () => _open(ss(a['body'])), child: Text(ss(a['body']), style: const TextStyle(color: Color(0xFF60A5FA), decoration: TextDecoration.underline, fontSize: 13)))),
        if (widget.extra.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 6, runSpacing: 6, children: widget.extra)),
      ]),
    );
  }
}
