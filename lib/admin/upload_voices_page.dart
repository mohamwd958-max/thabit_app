import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:http/http.dart' as http;
import '../api.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

/// Upload voices: a quick voice recorder (record → listen → confirm, no destination yet),
/// Anchors (before/after progress samples per trainee — fully working), and the incoming
/// "word has no real pronunciation" reports from the dictionary (approve = record the real
/// word and send it, same as the website's Reports > Missing voices; reject = dismiss).
class UploadVoicesPage extends StatefulWidget {
  const UploadVoicesPage({super.key});
  @override
  State<UploadVoicesPage> createState() => _UploadVoicesPageState();
}

class _UploadVoicesPageState extends State<UploadVoicesPage> with SingleTickerProviderStateMixin {
  late final TabController _tc = TabController(length: 3, vsync: this);

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        TabBar(controller: _tc, labelColor: Th.cream, unselectedLabelColor: kInk2, indicatorColor: kAc, tabs: const [Tab(text: 'Voice'), Tab(text: 'Anchors'), Tab(text: 'بلاغات القاموس')]),
        Expanded(
          child: TabBarView(controller: _tc, children: const [_VoiceTab(), _AnchorsTab(), _MissingVoicesTab()]),
        ),
      ]);
}

/// Shared tiny recorder: record → stop → listen → confirm/discard. Returns the local file path on confirm.
class Recorder extends StatefulWidget {
  final void Function(String path, int seconds) onConfirm;
  final String confirmLabel;
  const Recorder({super.key, required this.onConfirm, this.confirmLabel = 'تمام، استخدمه'});
  @override
  State<Recorder> createState() => _RecorderState();
}

class _RecorderState extends State<Recorder> {
  final _rec = AudioRecorder();
  final _pl = ja.AudioPlayer();
  bool _recording = false, _playing = false;
  String? _path;
  int _secs = 0;
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    _rec.dispose();
    _pl.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      if (!await _rec.hasPermission()) return _toast('اسمح للمايك عشان تسجّل');
      final dir = await getTemporaryDirectory();
      final p = '${dir.path}/rec-${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 22050, numChannels: 1), path: p);
      setState(() { _recording = true; _path = null; _secs = 0; });
      _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _secs++));
    } catch (e) {
      _toast('$e');
    }
  }

  Future<void> _stop() async {
    _t?.cancel();
    String? p;
    try { p = await _rec.stop(); } catch (_) {}
    if (!mounted) return;
    setState(() { _recording = false; _path = p; });
  }

  Future<void> _playToggle() async {
    if (_path == null) return;
    if (_playing) { await _pl.pause(); setState(() => _playing = false); return; }
    try {
      await _pl.setFilePath(_path!);
      _pl.playerStateStream.listen((st) {
        if (!mounted) return;
        if (st.processingState == ja.ProcessingState.completed) { _pl.pause(); _pl.seek(Duration.zero); }
        setState(() => _playing = st.playing && st.processingState != ja.ProcessingState.completed);
      });
      await _pl.play();
    } catch (e) {
      _toast('$e');
    }
  }

  void _discard() {
    final p = _path;
    setState(() { _path = null; _secs = 0; _playing = false; });
    if (p != null) File(p).delete().catchError((_) => File(p));
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    if (_path != null) {
      return Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        GestureDetector(onTap: _playToggle, child: Container(width: 40, height: 40, decoration: const BoxDecoration(color: kAc, shape: BoxShape.circle), child: Icon(_playing ? Icons.pause : Icons.play_arrow, color: Colors.black))),
        Text('$_secs ث', style: const TextStyle(color: kInk2)),
        OutlinedButton(onPressed: _discard, child: const Text('امسح وسجّل تاني')),
        FilledButton(onPressed: () { final p = _path!, s = _secs; setState(() { _path = null; _secs = 0; _playing = false; }); widget.onConfirm(p, s); }, child: Text(widget.confirmLabel)),
      ]);
    }
    if (_recording) {
      return Row(children: [
        const Icon(Icons.fiber_manual_record, color: Color(0xFFEF4444), size: 16),
        const SizedBox(width: 6),
        Text('بيسجّل… $_secs ث', style: const TextStyle(color: Th.cream)),
        const Spacer(),
        FilledButton(onPressed: _stop, style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)), child: const Text('⏹ وقّف')),
      ]);
    }
    return OutlinedButton.icon(onPressed: _start, icon: const Icon(Icons.mic, size: 18), label: const Text('🎙 سجّل'));
  }
}

class _VoiceTab extends StatefulWidget {
  const _VoiceTab();
  @override
  State<_VoiceTab> createState() => _VoiceTabState();
}

class _VoiceTabState extends State<_VoiceTab> {
  String _msg = '';
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const Hint('سجّل، اسمعه، وبعدين قرّر. (لسه من غير رفع — الخطوة دي هتتوصل بمكان لاحقًا.)'),
        const SizedBox(height: 10),
        Recorder(confirmLabel: 'تمام', onConfirm: (p, s) => setState(() => _msg = 'اتسجّل تسجيل ($s ث). مفيش وجهة ليه لسه.')),
        if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_msg, style: const TextStyle(color: kAc))),
      ]);
}

class _AnchorsTab extends StatefulWidget {
  const _AnchorsTab();
  @override
  State<_AnchorsTab> createState() => _AnchorsTabState();
}

class _AnchorsTabState extends State<_AnchorsTab> {
  List<Map<String, dynamic>> _students = [];
  Map<String, dynamic>? _sel;
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String _kind = 'text';
  DateTime _date = DateTime.now();
  final _details = TextEditingController();
  String? _recPath;
  int _recSecs = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await Adm.get('basic_info?select=id,trainee&order=trainee.asc') as List;
      _students = s.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (mounted) setState(() {});
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadRows() async {
    if (_sel == null) return;
    try {
      final r = await Adm.get('progress_anchors?trainee_id=eq.${_sel!['id']}&select=*&order=added_on.desc,id.desc') as List;
      if (mounted) setState(() => _rows = r.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (_) {}
  }

  String get _dateStr => '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';

  Future<void> _save() async {
    if (_sel == null) return;
    setState(() => _busy = true);
    try {
      String? mediaPath;
      if (_recPath != null) {
        final tid = ss(_sel!['id']);
        final path = '$tid/${DateTime.now().millisecondsSinceEpoch}-${(1000 + DateTime.now().microsecond % 9000)}.m4a';
        final f = File(_recPath!);
        final r = await http.post(Uri.parse('$sbUrl/storage/v1/object/anchors/$path'), headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': 'audio/mp4', 'x-upsert': 'false'}, body: await f.readAsBytes());
        if (r.statusCode >= 300) throw Exception('الرفع فشل (${r.statusCode})');
        mediaPath = path;
      }
      await Adm.post('progress_anchors', {'trainee_id': _sel!['id'], 'kind': _kind, 'added_on': _dateStr, 'details': _details.text.trim().isEmpty ? null : _details.text.trim(), 'media_path': mediaPath});
      _details.clear();
      setState(() { _recPath = null; _recSecs = 0; });
      await _loadRows();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتسجّل ✓')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: Th.cream));
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('اختار الطالب', style: TextStyle(color: kInk2, fontSize: 12)),
      const SizedBox(height: 4),
      DropdownButtonFormField<Map<String, dynamic>>(
        value: _sel,
        isExpanded: true,
        dropdownColor: const Color(0xFF17171A),
        style: const TextStyle(color: Th.cream),
        decoration: InputDecoration(filled: true, fillColor: const Color(0x14FFFFFF), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd))),
        items: [for (final s in _students) DropdownMenuItem(value: s, child: Text(ss(s['trainee']), overflow: TextOverflow.ellipsis))],
        onChanged: (v) { setState(() => _sel = v); _loadRows(); },
      ),
      if (_sel != null) ...[
        const SizedBox(height: 16),
        const Text('إضافة عيّنة جديدة', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final k in const {'voice': 'صوت', 'video': 'فيديو', 'text': 'كتابة', 'handwriting': 'خط اليد'}.entries)
            ChoiceChip(label: Text(k.value), selected: _kind == k.key, onSelected: (_) => setState(() => _kind = k.key), selectedColor: kAc, labelStyle: TextStyle(color: _kind == k.key ? Colors.black : Th.cream, fontWeight: FontWeight.w700), backgroundColor: Colors.transparent, side: const BorderSide(color: kGbd)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const Text('التاريخ: ', style: TextStyle(color: kInk2)),
          GestureDetector(
            onTap: () async {
              final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2024), lastDate: DateTime.now());
              if (d != null) setState(() => _date = d);
            },
            child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(border: Border.all(color: kGbd), borderRadius: BorderRadius.circular(10)), child: Text(_dateStr, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700))),
          ),
        ]),
        const SizedBox(height: 10),
        TextField(controller: _details, minLines: 2, maxLines: 6, style: const TextStyle(color: Th.cream), decoration: InputDecoration(hintText: 'تفاصيل حرة (إيه اللي سجّلناه وليه)', hintStyle: const TextStyle(color: kInk2), filled: true, fillColor: const Color(0x14FFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd)))),
        if (_kind == 'voice') ...[
          const SizedBox(height: 10),
          Recorder(onConfirm: (p, s) => setState(() { _recPath = p; _recSecs = s; }), confirmLabel: 'ضيفه للعيّنة'),
          if (_recPath != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('تسجيل جاهز ($_recSecs ث) ✓', style: const TextStyle(color: kAc))),
        ],
        const SizedBox(height: 12),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? '...' : 'احفظ العيّنة')),
        const SizedBox(height: 18),
        const Text('العيّنات المسجّلة', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (_rows.isEmpty) const Hint('لسه مفيش عيّنات.'),
        for (final r in _rows)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(border: Border.all(color: kGbd), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${ss(r['kind'])} · ${ss(r['added_on'])}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
              if (ss(r['details']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(ss(r['details']), style: const TextStyle(color: kInk2, fontSize: 13))),
              if (r['media_path'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('🎙 فيه تسجيل مرفق', style: const TextStyle(color: kAc, fontSize: 12))),
            ]),
          ),
      ],
    ]);
  }
}

class _MissingVoicesTab extends StatefulWidget {
  const _MissingVoicesTab();
  @override
  State<_MissingVoicesTab> createState() => _MissingVoicesTabState();
}

class _MissingVoicesTabState extends State<_MissingVoicesTab> {
  List<Map<String, dynamic>> _rows = [];
  Map<String, String> _names = {};
  bool _loading = true;
  final Map<dynamic, String> _recPath = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        Adm.get('missing_voices?status=eq.open&select=id,trainee_id,word,created_at&order=created_at.asc'),
        Adm.get('basic_info?select=id,trainee'),
      ]);
      _rows = (r[0] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      _names = {for (final x in (r[1] as List)) ss((x as Map)['id']): ss(x['trainee'])};
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _dismiss(dynamic id) async {
    try {
      await Adm.patch('missing_voices?id=eq.$id', {'status': 'dismissed', 'resolved_at': DateTime.now().toUtc().toIso8601String()});
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  /// Same flow the website's Reports > Missing voices uses: upload to audio-files, then admin_missing_resolve.
  Future<void> _approve(Map<String, dynamic> r) async {
    final p = _recPath[r['id']];
    if (p == null) return;
    setState(() => _busy = true);
    try {
      final path = 'words/missing/${r['id']}-${DateTime.now().millisecondsSinceEpoch}.m4a';
      final f = File(p);
      final rr = await http.post(Uri.parse('$sbUrl/storage/v1/object/audio-files/$path'), headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': 'audio/mp4', 'x-upsert': 'true'}, body: await f.readAsBytes());
      if (rr.statusCode >= 300) throw Exception('رفع الصوت فشل (${rr.statusCode})');
      final url = '$sbUrl/storage/v1/object/public/audio-files/$path';
      final w = ss(r['word']).trim();
      final ex = await Adm.get('words_table?word=eq.${Uri.encodeComponent(w)}&select=word&limit=1') as List;
      if (ex.isNotEmpty) {
        await Adm.patch('words_table?word=eq.${Uri.encodeComponent(w)}', {'audio_url': url});
      } else {
        await Adm.post('words_table', {'word': w, 'audio_url': url});
      }
      await Adm.rpc('admin_missing_resolve', {'p_id': r['id'], 'p_ar': null});
      _recPath.remove(r['id']);
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتثبّت وبُعتت للطالب ✓')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: Th.cream));
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Hint('كلمات اتبلّغت من "قاموسك" إنها مش موجودة. سجّل النطق الحقيقي وابعته، أو تجاهل البلاغ.'),
        const SizedBox(height: 10),
        if (_rows.isEmpty) const Hint('مفيش بلاغات دلوقتي ✓'),
        for (final r in _rows)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(border: Border.all(color: kGbd), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ss(r['word']), textDirection: TextDirection.ltr, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
              Text('${_names[ss(r['trainee_id'])] ?? '—'} · ${ss(r['created_at']).length >= 10 ? ss(r['created_at']).substring(0, 10) : ''}', style: const TextStyle(color: kInk2, fontSize: 12)),
              const SizedBox(height: 8),
              Recorder(key: ValueKey(r['id']), confirmLabel: 'جاهز', onConfirm: (p, s) => setState(() => _recPath[r['id']] = p)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                FilledButton(onPressed: (_recPath[r['id']] != null && !_busy) ? () => _approve(r) : null, child: const Text('ثبّت الصوت وابعت للطالب')),
                OutlinedButton(onPressed: () => _dismiss(r['id']), child: const Text('تجاهل', style: TextStyle(color: Color(0xFFEF4444)))),
              ]),
            ]),
          ),
      ]),
    );
  }
}
