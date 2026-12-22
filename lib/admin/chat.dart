import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:just_audio/just_audio.dart' as ja;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../theme.dart';
import 'adm.dart';
import 'status.dart';
import 'account_sheet.dart';
import 'ui.dart';

String mediaUrl(Map m) {
  final p = ss(m['media_path']);
  if (p.isEmpty) return '';
  return '$sbUrl/storage/v1/object/public/${ss(m['media_bucket']).isEmpty ? 'messenger' : m['media_bucket']}/${p.split('/').map(Uri.encodeComponent).join('/')}';
}

DateTime tOf(dynamic v) => (DateTime.tryParse('$v') ?? DateTime.now()).toLocal();
String hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String dayOf(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
/// Paragraph direction by the first strong letter: it starts Arabic → the whole line stays right-to-left (English words and ? ! . sit correctly inside it), starts English → left-to-right.
TextDirection dirOf(String t) {
  for (final r in t.runes) {
    if ((r >= 0x0590 && r <= 0x08FF) || (r >= 0xFB1D && r <= 0xFEFF)) return TextDirection.rtl;
    if ((r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A)) return TextDirection.ltr;
  }
  return TextDirection.rtl;
}

String prevOf(Map m) {
  final k = ss(m['kind']);
  if (k == 'audio') return 'رسالة صوتية';
  if (k == 'image') return 'صورة';
  if (k == 'file') return 'ملف';
  return ss(m['body']);
}

String _dayLabel(DateTime d) {
  final n = DateTime.now();
  if (dayOf(d) == dayOf(n)) return 'النهاردة';
  if (dayOf(d) == dayOf(n.subtract(const Duration(days: 1)))) return 'إمبارح';
  return dayOf(d);
}

// ---------------------------------------------------------------- Apple-style emoji pictures
const _emo = {'👍': '1f44d', '❤️': '2764-fe0f', '😂': '1f602', '🙏': '1f64f', '🔥': '1f525', '✅': '2705', '😮': '1f62e', '😢': '1f622'};

class Emo extends StatelessWidget {
  final String e;
  final double size;
  const Emo(this.e, {super.key, this.size = 26});
  @override
  Widget build(BuildContext context) {
    final code = _emo[e] ?? e.runes.map((r) => r.toRadixString(16)).join('-');
    return Image.network('https://cdn.jsdelivr.net/npm/emoji-datasource-apple@15.0.1/img/apple/64/$code.png', width: size, height: size, errorBuilder: (_, __, ___) => Text(e, style: TextStyle(fontSize: size * .8)));
  }
}

// ---------------------------------------------------------------- chat wallpaper (our own doodles)
class _Wallpaper extends StatelessWidget {
  const _Wallpaper();
  static const _words = ['Speaking', 'Listening', 'Fluency', 'Accent', 'Vocabulary', 'Grammar', 'Pronunciation', 'Confidence', 'Tone', 'Phrases', 'Practice', 'نطق', 'استماع', 'طلاقة', 'مخارج الحروف', 'مفردات', 'ثقة', 'تدريب', 'جُمل', 'ثابت', 'THABIT'];
  static const _icons = [Icons.headset_mic_outlined, Icons.chat_bubble_outline, Icons.mic_none, Icons.record_voice_over_outlined, Icons.graphic_eq, Icons.forum_outlined, Icons.support_agent, Icons.hearing, Icons.volume_up_outlined, Icons.translate, Icons.menu_book_outlined, Icons.spellcheck, Icons.psychology_alt_outlined, Icons.school_outlined, Icons.call_outlined];
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (c, bx) {
      const cell = 54.0;
      final cols = (bx.maxWidth / cell).ceil() + 1, rows = (bx.maxHeight / cell).ceil() + 1;
      final rnd = math.Random(7);
      final kids = <Widget>[];
      for (var r = 0; r < rows; r++) {
        for (var q = 0; q < cols; q++) {
          final dx = q * cell + (r.isOdd ? cell / 2 : 0) + rnd.nextDouble() * 12 - 6, dy = r * cell + rnd.nextDouble() * 12 - 6;
          final k = rnd.nextInt(10);
          const col = Color(0x2EFFFFFF);
          Widget w;
          if (k == 0) {
            w = Image.asset('assets/logo_white.png', width: 17 + rnd.nextDouble() * 5, color: col);
          } else if (k == 1) {
            w = Image.asset('assets/wordmark_ar.png', width: 30 + rnd.nextDouble() * 8, color: col);
          } else if (k <= 4) {
            final t = _words[rnd.nextInt(_words.length)];
            w = Text(t, style: TextStyle(color: col, fontWeight: FontWeight.w800, fontSize: 8.5 + rnd.nextDouble() * 2.5, letterSpacing: t == 'THABIT' ? 1.5 : 0));
          } else {
            w = Icon(_icons[rnd.nextInt(_icons.length)], size: 15 + rnd.nextDouble() * 6, color: col);
          }
          kids.add(Positioned(left: dx, top: dy, width: cell, height: cell, child: Center(child: Transform.rotate(angle: (rnd.nextDouble() - .5) * .7, child: w))));
        }
      }
      return ClipRect(child: Stack(children: kids));
    });
  }
}

// ---------------------------------------------------------------- read dots
class _Dots extends StatelessWidget {
  final bool read, pending, fail;
  const _Dots({required this.read, required this.pending, required this.fail});
  @override
  Widget build(BuildContext context) {
    final col = fail ? const Color(0xFFEF4444) : (read ? const Color(0xFF34D399) : const Color(0xFF8E8E93));
    Widget d() => Container(width: 6, height: 6, margin: const EdgeInsets.only(left: 2), decoration: BoxDecoration(color: col, shape: BoxShape.circle));
    return Row(mainAxisSize: MainAxisSize.min, children: [d(), if (!pending && !fail) d()]);
  }
}

// ---------------------------------------------------------------- swipe: right = reply, left = menu
class _Swipe extends StatefulWidget {
  final Widget child;
  final VoidCallback onReply, onMenu;
  const _Swipe({required this.child, required this.onReply, required this.onMenu});
  @override
  State<_Swipe> createState() => _SwipeState();
}

class _SwipeState extends State<_Swipe> {
  double dx = 0;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: (d) => setState(() => dx = (dx + d.delta.dx).clamp(-80.0, 80.0)),
      onHorizontalDragEnd: (_) {
        final v = dx;
        setState(() => dx = 0);
        if (v > 52) widget.onReply();
        if (v < -52) widget.onMenu();
      },
      child: Stack(children: [
        if (dx.abs() > 12) Positioned.fill(child: Align(alignment: dx > 0 ? Alignment.centerLeft : Alignment.centerRight, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Icon(dx > 0 ? Icons.reply : Icons.more_horiz, color: kInk2)))),
        Transform.translate(offset: Offset(dx, 0), child: widget.child),
      ]),
    );
  }
}

// ---------------------------------------------------------------- voice note (play left, wave, speed right)
ja.AudioPlayer? _curPlayer;

class _WavePainter extends CustomPainter {
  final List<double> bars;
  final double progress, phase;
  final bool playing;
  _WavePainter(this.bars, this.progress, this.phase, this.playing);
  @override
  void paint(Canvas c, Size s) {
    final n = bars.length, w = s.width / n;
    for (var i = 0; i < n; i++) {
      final f = i / n, done = f <= progress;
      var h = bars[i] * s.height;
      if (playing) {
        final dist = (f - progress).abs();
        if (dist < .12) h *= 1 + .45 * math.sin(phase * 6 + i) * (1 - dist / .12);
      }
      final p = Paint()
        ..color = done ? kAc : const Color(0x55FFFFFF)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w * .55;
      final x = i * w + w / 2;
      c.drawLine(Offset(x, (s.height - h) / 2), Offset(x, (s.height + h) / 2), p);
    }
  }

  @override
  bool shouldRepaint(_WavePainter o) => true;
}

class _Voice extends StatefulWidget {
  final String url;
  final int dur, seed;
  final bool preload;
  const _Voice({required this.url, required this.dur, required this.seed, this.preload = false});
  @override
  State<_Voice> createState() => _VoiceState();
}

class _VoiceState extends State<_Voice> with SingleTickerProviderStateMixin {
  final _p = ja.AudioPlayer();
  late final AnimationController _an = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  bool _play = false, _ready = false, _busy = false;
  Duration _pos = Duration.zero, _len = Duration.zero;
  double _rate = 1;
  late final List<double> _bars;
  final List<StreamSubscription> _subs = [];

  @override
  void initState() {
    super.initState();
    final r = math.Random(widget.seed);
    _bars = List.generate(34, (i) => .22 + .78 * (math.sin(i * .55 + r.nextDouble() * 2) * .5 + .5) * (.5 + r.nextDouble() * .5));
    _len = Duration(seconds: widget.dur);
    _subs.add(_p.positionStream.listen((d) => mounted ? setState(() => _pos = d) : null));
    _subs.add(_p.durationStream.listen((d) => mounted && d != null && d.inMilliseconds > 0 ? setState(() => _len = d) : null));
    _subs.add(_p.playerStateStream.listen((st) {
      if (!mounted) return;
      if (st.processingState == ja.ProcessingState.completed) {
        _p.pause();
        _p.seek(Duration.zero);
        setState(() => _play = false);
      } else {
        setState(() => _play = st.playing);
      }
    }));
    if (widget.preload) _prepare().catchError((_) {});
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _an.dispose();
    _p.dispose();
    super.dispose();
  }

  String _f(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> _prepare() async {
    if (_ready) return;
    try {
      await _p.setUrl(widget.url);
    } catch (_) {
      // fall back to a local copy
      final r = await http.get(Uri.parse(widget.url));
      if (r.statusCode >= 300) throw Exception('الملف مش موجود (${r.statusCode})');
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/play-${widget.url.hashCode}.m4a');
      await f.writeAsBytes(r.bodyBytes);
      await _p.setFilePath(f.path);
    }
    _ready = true;
  }

  Future<void> _toggle() async {
    if (widget.url.isEmpty || _busy) return;
    if (_play) {
      await _p.pause();
      return;
    }
    setState(() => _busy = true);
    try {
      if (_curPlayer != null && _curPlayer != _p) await _curPlayer!.pause();
      await _prepare();
      _curPlayer = _p;
      await _p.setSpeed(_rate);
      _p.play();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('الصوت ما اشتغلش: $e')));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final tot = _len.inMilliseconds <= 0 ? 1 : _len.inMilliseconds, prog = (_pos.inMilliseconds / tot).clamp(0.0, 1.0);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: 250,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(onTap: _toggle, child: Container(width: 40, height: 40, decoration: const BoxDecoration(color: kAc, shape: BoxShape.circle), child: _busy ? const Padding(padding: EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black)) : Icon(_play ? Icons.pause : Icons.play_arrow, color: Colors.black))),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                LayoutBuilder(builder: (c, bx) => GestureDetector(
                      onTapDown: (d) async {
                        if (!_ready) return;
                        await _p.seek(Duration(milliseconds: (d.localPosition.dx / bx.maxWidth * tot).round()));
                      },
                      child: AnimatedBuilder(animation: _an, builder: (_, __) => CustomPaint(size: Size(bx.maxWidth, 28), painter: _WavePainter(_bars, prog, _an.value, _play))),
                    )),
                Align(alignment: Alignment.centerLeft, child: Text(_play || _pos > Duration.zero ? _f(_pos) : _f(_len), style: const TextStyle(color: kInk2, fontSize: 10.5))),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              _rate = _rate == 1 ? 1.5 : (_rate == 1.5 ? 2 : 1);
              _p.setSpeed(_rate).catchError((_) {});
              setState(() {});
            },
            child: Container(width: 34, height: 34, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x22FFFFFF), border: Border.all(color: kGbd)), child: Text('${_rate == 1 ? '1' : _rate}x', style: const TextStyle(color: Th.cream, fontSize: 11.5, fontWeight: FontWeight.w900))),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- chat
class ChatPage extends StatefulWidget {
  final String name;
  final String? id;
  final int count;
  final String? avatar;
  final String bio;
  const ChatPage({super.key, required this.name, this.id, this.count = 0, this.avatar, this.bio = ''});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with SingleTickerProviderStateMixin {
  String? _avatar;

  /// pick a photo (squared and shrunk by the picker) and save it as this person's picture
  Future<void> _changeAvatar() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 320, maxHeight: 320, imageQuality: 85);
    if (x == null) return;
    try {
      final b = await x.readAsBytes();
      final url = 'data:image/jpeg;base64,${base64Encode(b)}';
      await Adm.rpc('admin_set_avatar', {'p_trainee': widget.name, 'p_url': url});
      if (mounted) setState(() => _avatar = url);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر حفظ الصورة: $e')));
    }
  }

  List<Map<String, dynamic>> _msgs = [];
  final List<Map<String, dynamic>> _pend = [];
  Map<String, Map<String, dynamic>> _mk = {};
  bool _loaded = false;
  String _quote = '', _editing = '';
  final _c = TextEditingController();
  Timer? _tm, _tt;
  String? _typSent, _peer; // what I am showing the student / what the student is doing
  DateTime _typAt = DateTime(2000), _keyAt = DateTime(2000);
  final _rec = AudioRecorder();
  bool _recording = false, _recPaused = false;
  String? _reviewPath;
  final ja.AudioPlayer _rv = ja.AudioPlayer();
  bool _rvPlay = false;
  int _recS = 0;
  Timer? _recT;
  String? _folder;
  List<Map<String, dynamic>> _pins = [];
  Set<String> _recentAudio = {};
  final Map<String, GlobalKey> _keys = {};
  final ScrollController _sc = ScrollController();
  String _hl = '';
  List<Map<String, dynamic>> _tasks = []; // tool_tasks (tool = messenger): same table the website uses
  int? _firstUnread;
  bool _firstLoad = true;
  late final AnimationController _sk = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  String get _q => 'trainee_messages?trainee=eq.${Uri.encodeComponent(widget.name)}';

  @override
  void initState() {
    super.initState();
    _pull();
    _tm = Timer.periodic(const Duration(seconds: 3), (_) => _pull());
    _tt = Timer.periodic(const Duration(seconds: 2), (_) => _syncTyping());
  }

  /// Tells the student I am typing / recording (and clears it), and reads whether he is.
  Future<void> _syncTyping() async {
    final want = (_recording && !_recPaused) ? 'recording' : (_c.text.trim().isNotEmpty && DateTime.now().difference(_keyAt).inSeconds < 5 ? 'typing' : null);
    try {
      if (want == null) {
        if (_typSent != null) {
          _typSent = null;
          await Adm.delete('msg_typing?trainee=eq.${Uri.encodeComponent(widget.name)}&who=eq.admin');
        }
      } else if (want != _typSent || DateTime.now().difference(_typAt).inSeconds >= 3) {
        _typSent = want;
        _typAt = DateTime.now();
        await Adm.upsert('msg_typing?on_conflict=trainee,who', {'trainee': widget.name, 'who': 'admin', 'kind': want, 'at': DateTime.now().toUtc().toIso8601String()});
      }
      final r = await Adm.get('msg_typing?trainee=eq.${Uri.encodeComponent(widget.name)}&who=eq.student&select=kind,at&limit=1') as List;
      String? k;
      if (r.isNotEmpty) {
        final t = DateTime.tryParse(ss(r.first['at']));
        if (t != null && DateTime.now().toUtc().difference(t.toUtc()).inSeconds < 7) k = ss(r.first['kind']);
      }
      if (mounted && k != _peer) setState(() => _peer = k);
    } catch (_) {}
  }

  @override
  void dispose() {
    _tm?.cancel();
    _tt?.cancel();
    if (_typSent != null) Adm.delete('msg_typing?trainee=eq.${Uri.encodeComponent(widget.name)}&who=eq.admin').catchError((_) {});
    _recT?.cancel();
    _sk.dispose();
    _rv.dispose();
    _rec.dispose();
    _c.dispose();
    super.dispose();
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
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
              o[x['side'] == 'trainer' ? 'rr_at' : 'rt_at'] = ss(x['at']);
            } else if (k == 'edit') {
              o['ed'] = ss(x['body']);
            }
          }
        } catch (_) {}
      }
      List<Map<String, dynamic>> pins = _pins, tasks = _tasks;
      try {
        pins = (await Adm.all('msg_pins?trainee=eq.${Uri.encodeComponent(widget.name)}&kind=eq.pin&done_at=is.null&select=*&order=created_at.desc')).where((p) => p['due_at'] == null || DateTime.parse('${p['due_at']}').isAfter(DateTime.now())).toList();
      } catch (_) {}
      if (widget.id != null) {
        try {
          final tt = await Adm.all('tool_tasks?trainee_id=eq.${widget.id}&tool=eq.messenger&select=*&order=task_no.asc');
          tasks = tt.where(_taskActive).toList();
        } catch (_) {}
      }
      if (_firstLoad) {
        final u = m.where((e) => e['sender'] == 'trainee' && e['read_at'] == null).toList();
        _firstUnread = u.isEmpty ? null : (u.first['id'] as num).toInt();
        _firstLoad = false;
      }
      if (m.any((e) => e['sender'] == 'trainee' && e['read_at'] == null)) {
        Adm.patch('$_q&sender=eq.trainee&read_at=is.null', {'read_at': DateTime.now().toUtc().toIso8601String()}).catchError((_) {});
      }
      if (!mounted) return;
      setState(() {
        _msgs = m;
        _mk = mk;
        _pins = pins;
        _tasks = tasks;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  // ---- sending (instant: the bubble shows at once, one grey dot until the server has it)
  Map<String, dynamic> _temp(String kind, {String? body}) {
    final t = {'id': 't${DateTime.now().microsecondsSinceEpoch}', 'sender': 'trainer', 'kind': kind, 'body': body, 'created_at': DateTime.now().toUtc().toIso8601String(), 'quote': _quote.isEmpty ? null : _quote, '_p': true};
    setState(() {
      _pend.add(t);
      _quote = '';
    });
    return t;
  }

  Future<void> _send() async {
    final v = _c.text.trim();
    if (v.isEmpty) return;
    if (_editing.isNotEmpty && widget.id != null) {
      final id = _editing;
      _c.clear();
      setState(() => _editing = '');
      try {
        await Adm.rpc('admin_msg_mark', {'p_trainee_id': widget.id, 'p_message_id': id, 'p_kind': 'edit', 'p_emoji': null, 'p_text': v});
        _pull();
      } catch (e) {
        _toast('$e');
      }
      return;
    }
    final link = RegExp(r'^(https?://|www\.)\S+$', caseSensitive: false).hasMatch(v);
    final t = _temp(link ? 'link' : 'text', body: v);
    _c.clear();
    try {
      await Adm.post('trainee_messages', {'trainee': widget.name, 'sender': 'trainer', 'kind': link ? 'link' : 'text', 'body': v, 'quote': t['quote']});
      await _pull();
      setState(() => _pend.remove(t));
    } catch (e) {
      setState(() => t['_f'] = true);
    }
  }

  String _mime(String ext) => const {'pdf': 'application/pdf', 'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp', 'gif': 'image/gif', 'm4a': 'audio/mp4', 'mp3': 'audio/mpeg', 'doc': 'application/msword', 'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'xls': 'application/vnd.ms-excel', 'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'txt': 'text/plain'}[ext.toLowerCase()] ?? 'application/octet-stream';

  Future<void> _sendMedia(String kind, File f, String ext, {int dur = 0, String? name}) async {
    if (widget.id == null) return _toast('الطالب ده ملوش ملف، مينفعش أبعت له ملفات.');
    if (await f.length() > 50 * 1024 * 1024) return _toast('الملف كبير (أقصى حاجة 50 ميجا)');
    final t = _temp(kind, body: kind == 'file' ? (name ?? 'file.$ext') : null);
    try {
      _folder ??= await Adm.rpc('admin_msg_folder', {'p_trainee_id': widget.id}) as String?;
      if (_folder == null || _folder!.length != 32) throw Exception('مفيش فولدر للطالب');
      final path = '$_folder/${DateTime.now().millisecondsSinceEpoch}-${randTag()}.$ext';
      final r = await http.post(Uri.parse('$sbUrl/storage/v1/object/messenger/$path'), headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': _mime(ext), 'x-upsert': 'false'}, body: await f.readAsBytes());
      if (r.statusCode >= 300) throw Exception('الرفع فشل (${r.statusCode})');
      await Adm.post('trainee_messages', {'trainee': widget.name, 'sender': 'trainer', 'kind': kind, 'body': kind == 'file' ? (name ?? 'file.$ext') : null, 'media_bucket': 'messenger', 'media_path': path, 'duration_s': kind == 'audio' ? dur : null, 'quote': t['quote']});
      await _pull();
      setState(() => _pend.remove(t));
    } catch (e) {
      setState(() => t['_f'] = true);
      _toast('ما اتبعتش: $e');
    }
  }

  Future<void> _pick(bool image) async {
    final r = await FilePicker.platform.pickFiles(type: image ? FileType.image : FileType.any, allowMultiple: false);
    final x = r?.files.single;
    if (x == null || x.path == null) return;
    final ext = (x.extension ?? '').toLowerCase();
    await _sendMedia(image ? 'image' : 'file', File(x.path!), ext.isEmpty ? (image ? 'jpg' : 'bin') : ext, name: x.name);
  }

  Future<void> _camera() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 82, maxWidth: 1600);
      if (x == null) return;
      await _sendMedia('image', File(x.path), 'jpg');
    } catch (e) {
      _toast('الكاميرا: $e');
    }
  }

  void _attach() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.image_outlined, color: Th.cream), title: const Text('صورة', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _pick(true); }),
          ListTile(leading: const Icon(Icons.picture_as_pdf_outlined, color: Th.cream), title: const Text('PDF أو ملف', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _pick(false); }),
          ListTile(leading: const Icon(Icons.task_alt, color: Th.cream), title: const Text('Task بمدّة (بتتثبّت فوق)', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _newTask(); }),
        ]),
      ),
    );
  }

  // ---- tap the mic to record: pause / resume, stop to listen, delete, or send
  Future<void> _recStart() async {
    try {
      if (!await _rec.hasPermission()) return _toast('اسمح للمايك عشان تسجّل');
      final dir = await getTemporaryDirectory();
      await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 22050, numChannels: 1), path: '${dir.path}/vn-${DateTime.now().millisecondsSinceEpoch}.m4a');
      HapticFeedback.mediumImpact();
      setState(() {
        _recording = true;
        _recPaused = false;
        _reviewPath = null;
        _recS = 0;
      });
      _recT = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!_recPaused) setState(() => _recS++);
      });
    } catch (e) {
      _toast('التسجيل ما بدأش: $e');
    }
  }

  Future<void> _recPause() async {
    try {
      if (_recPaused) {
        await _rec.resume();
      } else {
        await _rec.pause();
      }
      setState(() => _recPaused = !_recPaused);
    } catch (e) {
      _toast('$e');
    }
  }

  /// Stop and keep the file so it can be played back before sending.
  Future<void> _recFinish() async {
    _recT?.cancel();
    String? p;
    try {
      p = await _rec.stop();
    } catch (_) {}
    if (p == null) {
      setState(() => _recording = false);
      return;
    }
    try {
      await _rv.setFilePath(p);
      _rv.playerStateStream.listen((st) {
        if (!mounted) return;
        if (st.processingState == ja.ProcessingState.completed) {
          _rv.pause();
          _rv.seek(Duration.zero);
        }
        setState(() => _rvPlay = st.playing && st.processingState != ja.ProcessingState.completed);
      });
    } catch (_) {}
    setState(() {
      _recording = false;
      _reviewPath = p;
    });
  }

  Future<void> _recDiscard() async {
    _recT?.cancel();
    String? p = _reviewPath;
    if (_recording) {
      try {
        p = await _rec.stop();
      } catch (_) {}
    }
    await _rv.stop();
    setState(() {
      _recording = false;
      _reviewPath = null;
      _rvPlay = false;
    });
    if (p != null) {
      final f = File(p);
      f.delete().catchError((_) => f);
    }
  }

  Future<void> _recSend() async {
    if (_recording) await _recFinish();
    final p = _reviewPath;
    if (p == null) return;
    final dur = _recS;
    await _rv.stop();
    setState(() {
      _reviewPath = null;
      _rvPlay = false;
    });
    if (dur < 1) return _toast('التسجيل قصير أوي');
    final f = File(p);
    await _sendMedia('audio', f, 'm4a', dur: dur);
    f.delete().catchError((_) => f);
  }

  // ---- reactions / menu
  Future<void> _mark(Map m, String kind, [String? emoji]) async {
    if (widget.id == null) return;
    try {
      await Adm.rpc('admin_msg_mark', {'p_trainee_id': widget.id, 'p_message_id': '${m['id']}', 'p_kind': kind, 'p_emoji': emoji, 'p_text': null});
      await _pull();
    } catch (e) {
      _toast('$e');
    }
  }

  // same rule as the website (tkActive): shown until the student says "فهمت" AND the range days are over
  bool _taskActive(Map t) {
    if (t['seen_at'] == null || nn(t['range_days']) == 0) return true;
    return DateTime.now().isBefore(DateTime.parse('${t['created_at']}').add(Duration(days: nn(t['range_days']).toInt())));
  }

  int get _pinCount => _pins.length + _tasks.length;

  Map<String, dynamic>? _pinOf(Map m) {
    for (final p in _pins) {
      if (p['kind'] == 'pin' && '${p['message_id']}' == '${m['id']}') return p;
    }
    return null;
  }

  Future<void> _togglePin(Map<String, dynamic> m) async {
    final ex = _pinOf(m);
    try {
      if (ex != null) {
        await Adm.patch('msg_pins?id=eq.${ex['id']}', {'done_at': DateTime.now().toUtc().toIso8601String()});
      } else {
        if (_pinCount >= 3) return _toast('أقصى حاجة 3 حاجات مثبّتة. شيل واحدة الأول.');
        final dur = await showModalBottomSheet<int>(
          context: context,
          backgroundColor: const Color(0xF01A1A1E),
          builder: (c) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Padding(padding: EdgeInsets.all(14), child: Text('تثبّتها لمدة قد إيه؟', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16))),
              for (final o in const [(24, '24 ساعة'), (72, '3 أيام'), (168, 'أسبوع'), (720, 'شهر'), (8760, 'سنة'), (0, 'من غير مدة')]) ListTile(title: Text(o.$2, style: const TextStyle(color: Th.cream)), onTap: () => Navigator.pop(c, o.$1)),
            ]),
          ),
        );
        if (dur == null) return;
        final t = ss(mk0(m)).isEmpty ? prevOf(m) : mk0(m);
        await Adm.post('msg_pins', {'trainee': widget.name, 'kind': 'pin', 'message_id': m['id'], 'title': t.length > 140 ? t.substring(0, 140) : t, 'due_at': dur == 0 ? null : DateTime.now().toUtc().add(Duration(hours: dur)).toIso8601String()});
      }
      await _pull();
    } catch (e) {
      _toast('$e');
    }
  }

  String mk0(Map m) => ss(_mk['${m['id']}']?['ed']).isNotEmpty ? ss(_mk['${m['id']}']!['ed']) : prevOf(m);

  Future<void> _newTask() async {
    if (widget.id == null) return _toast('الطالب ده ملوش ملف.');
    if (_pinCount >= 3) return _toast('أقصى حاجة 3 حاجات مثبّتة. شيل واحدة الأول.');
    final sub = TextEditingController(), body = TextEditingController();
    var days = 3;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => AlertDialog(
          backgroundColor: const Color(0xFF17171A),
          title: const Text('Task جديدة', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: sub, autofocus: true, maxLength: 200, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'Subject · الموضوع')),
              TextField(controller: body, maxLength: 1000, minLines: 2, maxLines: 5, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'Content · المحتوى')),
              const SizedBox(height: 8),
              const Text('المدة (Range) بالأيام', style: TextStyle(color: kInk2, fontSize: 12)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, children: [for (final n in [1, 2, 3, 5, 7, 10, 14]) ChoiceChip(label: Text('$n'), selected: days == n, onSelected: (_) => setS(() => days = n))]),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('ضيف المهمة'))],
        ),
      ),
    );
    if (ok != true) return;
    final st = sub.text.trim(), bt = body.text.trim();
    if (st.isEmpty && bt.isEmpty) return _toast('اكتب الموضوع أو المحتوى الأول.');
    try {
      await Adm.post('tool_tasks', {'trainee_id': widget.id, 'tool': 'messenger', 'subject': st, 'body': bt, 'range_days': days, 'remind_count': null, 'remind_days': null});
      final t = _temp('text', body: '📌 Task: ${st.isEmpty ? bt : st}${st.isNotEmpty && bt.isNotEmpty ? '\n$bt' : ''}\n⏳ المدة: $days ${days == 1 ? 'يوم' : 'أيام'}');
      await Adm.post('trainee_messages', {'trainee': widget.name, 'sender': 'trainer', 'kind': 'text', 'body': t['body']});
      await _pull();
      setState(() => _pend.remove(t));
      _toast('اتضافت المهمة ✓');
    } catch (e) {
      _toast('❌ $e');
    }
  }

  /// Tapping a reply's quote scrolls back to the original message (even if it is far up and not built yet).
  Future<void> _jumpQuote(Map m) async {
    final all = [..._msgs, ..._pend];
    final i = all.indexWhere((x) => '${x['id']}' == '${m['id']}');
    final q = ss(m['quote']);
    String? id;
    for (var k = (i < 0 ? all.length : i) - 1; k >= 0; k--) {
      if (prevOf(all[k]) == q) { id = '${all[k]['id']}'; break; }
    }
    if (id == null) return;
    for (var n = 0; n < 60 && _keys[id]?.currentContext == null && _sc.hasClients; n++) {
      await _sc.animateTo(math.min(_sc.position.maxScrollExtent, _sc.offset + 900), duration: const Duration(milliseconds: 120), curve: Curves.linear);
      if (_sc.offset >= _sc.position.maxScrollExtent - 1) { await Future.delayed(const Duration(milliseconds: 60)); if (_keys[id]?.currentContext == null) break; }
    }
    return _jumpTo(id);
  }

  Future<void> _jumpTo(String id) async {
    final ctx = _keys[id]?.currentContext;
    if (ctx == null) return;
    setState(() => _hl = id);
    await Scrollable.ensureVisible(ctx, alignment: .35, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    Future.delayed(const Duration(milliseconds: 1800), () => mounted ? setState(() => _hl = '') : null);
  }

  void _pinOpen(Map<String, dynamic> p) {
    if (p['kind'] == 'pin' && p['message_id'] != null && _keys['${p['message_id']}']?.currentContext != null) {
      _jumpTo('${p['message_id']}');
      return;
    }
    final task = p['tool'] == 'messenger' && p.containsKey('task_no');
    String? left;
    var over = false;
    if (task && nn(p['range_days']) > 0) {
      final d = DateTime.parse('${p['created_at']}').add(Duration(days: nn(p['range_days']).toInt())).difference(DateTime.now());
      over = d.isNegative;
      left = over ? 'عدّى ميعادها' : 'فاضل ${d.inDays > 0 ? '${d.inDays} يوم' : '${d.inHours} ساعة'}';
    }
    final title = task ? [ss(p['subject']), ss(p['body'])].where((e) => e.isNotEmpty).join('\n') : ss(p['title']);
    showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF17171A),
        title: Text(task ? 'Task #${p['task_no']}' : 'رسالة مثبّتة', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          SelectableText(title, style: const TextStyle(color: Th.cream, height: 1.5)),
          if (task) Padding(padding: const EdgeInsets.only(top: 10), child: Text(p['seen_at'] != null ? 'قال فهمت ✓' : 'لسه ما قالش فهمت', style: const TextStyle(color: kInk2, fontSize: 12.5))),
          if (left != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('المدة: ${p['range_days']} يوم · $left', style: TextStyle(color: over ? const Color(0xFFEF4444) : kAc, fontWeight: FontWeight.w700))),
        ]),
        actions: [
          TextButton(onPressed: () { Navigator.pop(d); _closePin(p, task); }, child: Text(task ? 'احذف المهمة' : 'شيل التثبيت', style: const TextStyle(color: Color(0xFFF87171)))),
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إغلاق')),
        ],
      ),
    );
  }

  Future<void> _closePin(Map<String, dynamic> p, bool task) async {
    try {
      if (task) {
        await Adm.delete('tool_tasks?id=eq.${p['id']}');
      } else {
        await Adm.patch('msg_pins?id=eq.${p['id']}', {'done_at': DateTime.now().toUtc().toIso8601String()});
      }
      await _pull();
    } catch (e) {
      _toast('$e');
    }
  }

  Widget _pinBar() {
    final all = [..._tasks, ..._pins].take(3).toList();
    if (all.isEmpty) return const SizedBox.shrink();
    return Container(
      color: const Color(0xEE17171A),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: Row(children: [
        for (final p in all)
          Expanded(
            child: GestureDetector(
              onTap: () => _pinOpen(p),
              child: Builder(builder: (_) {
                final task = p.containsKey('task_no');
                final over = task && nn(p['range_days']) > 0 && DateTime.parse('${p['created_at']}').add(Duration(days: nn(p['range_days']).toInt())).isBefore(DateTime.now());
                final label = task ? (ss(p['subject']).isNotEmpty ? ss(p['subject']) : ss(p['body'])) : ss(p['title']);
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: over ? const Color(0xFFEF4444) : (task ? kAc : kGbd)), color: const Color(0x14FFFFFF)),
                  child: Row(children: [
                    Icon(task ? Icons.task_alt : Icons.push_pin_outlined, size: 14, color: over ? const Color(0xFFEF4444) : (task ? kAc : kInk2)),
                    const SizedBox(width: 5),
                    Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Th.cream, fontSize: 11.5))),
                  ]),
                );
              }),
            ),
          ),
      ]),
    );
  }

  void _react(Map<String, dynamic> m) {
    if ('${m['id']}'.startsWith('t')) return;
    final cur = ss(_mk['${m['id']}']?['rr']), mk = _mk['${m['id']}'] ?? {};
    String when(dynamic v) {
      final d = DateTime.tryParse(ss(v))?.toLocal();
      return d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} · ${d.day}/${d.month}';
    }
    final info = <Widget>[
      if (ss(mk['rr']).isNotEmpty)
        ListTile(dense: true, leading: Emo(ss(mk['rr']), size: 24), title: const Text('أنت', style: TextStyle(color: Th.cream)), subtitle: Text(when(mk['rr_at']), style: const TextStyle(color: kInk2)), trailing: const Text('اضغط لمسحها', style: TextStyle(color: Color(0xFFF87171), fontSize: 12)), onTap: () { Navigator.pop(context); _mark(m, 'unreact', null); }),
      if (ss(mk['rt']).isNotEmpty) ListTile(dense: true, leading: Emo(ss(mk['rt']), size: 24), title: Text(widget.name, style: const TextStyle(color: Th.cream)), subtitle: Text(when(mk['rt_at']), style: const TextStyle(color: kInk2))),
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ...info,
            if (info.isNotEmpty) const Divider(color: kGbd),
            Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
            for (final e in _emo.keys)
              GestureDetector(
                onTap: () { Navigator.pop(c); _mark(m, cur == e ? 'unreact' : 'react', cur == e ? null : e); },
                child: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(shape: BoxShape.circle, color: cur == e ? kAc.withOpacity(.25) : const Color(0x14FFFFFF)), child: Emo(e, size: 30)),
              ),
          ]),
          ]),
        ),
      ),
    );
  }

  void _menu(Map<String, dynamic> m) {
    if ('${m['id']}'.startsWith('t')) return;
    final mine = m['sender'] == 'trainer', k = ss(m['kind']), text = k == 'text' || k.isEmpty;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.reply, color: Th.cream), title: const Text('رد', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); setState(() { _quote = prevOf(m); _editing = ''; }); }),
          ListTile(leading: Icon(_pinOf(m) != null ? Icons.push_pin : Icons.push_pin_outlined, color: Th.cream), title: Text(_pinOf(m) != null ? 'إلغاء التثبيت' : 'تثبيت', style: const TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _togglePin(m); }),
          ListTile(leading: const Icon(Icons.copy, color: Th.cream), title: const Text('نسخ', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); Clipboard.setData(ClipboardData(text: prevOf(m))); }),
          if (mine && text) ListTile(leading: const Icon(Icons.edit_outlined, color: Th.cream), title: const Text('تعديل', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); setState(() { _editing = '${m['id']}'; final ed = ss(_mk['${m['id']}']?['ed']); _c.text = ed.isEmpty ? ss(m['body']) : ed; _quote = ''; }); }),
          ListTile(leading: const Icon(Icons.delete_outline, color: Color(0xFFF87171)), title: const Text('مسح عندي', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _mark(m, 'del_me'); }),
          if (mine) ListTile(leading: const Icon(Icons.delete_forever_outlined, color: Color(0xFFF87171)), title: const Text('مسح للكل', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); _mark(m, 'del_all'); }),
        ]),
      ),
    );
  }

  // ---- bubbles
  Widget _bubble(Map<String, dynamic> m) {
    final id = '${m['id']}', mk = _mk[id] ?? {}, mine = m['sender'] == 'trainer', k = ss(m['kind']);
    final deleted = mk['all'] == true, pend = m['_p'] == true, fail = m['_f'] == true;
    Widget body;
    if (deleted) {
      body = const Text('الرسالة دي اتمسحت', style: TextStyle(color: kInk2, fontStyle: FontStyle.italic, fontSize: 13));
    } else if (k == 'audio') {
      body = pend ? const SizedBox(width: 236, height: 38, child: Center(child: Text('بيترفع…', style: TextStyle(color: kInk2, fontSize: 12)))) : _Voice(url: mediaUrl(m), dur: nn(m['duration_s']).toInt(), seed: id.hashCode, preload: _recentAudio.contains(id));
    } else if (k == 'image') {
      final u = mediaUrl(m);
      body = u.isEmpty ? const SizedBox(width: 120, height: 60, child: Center(child: Text('بيترفع…', style: TextStyle(color: kInk2, fontSize: 12)))) : GestureDetector(onTap: () => showDialog<void>(context: context, builder: (_) => Dialog(backgroundColor: Colors.black, insetPadding: EdgeInsets.zero, child: InteractiveViewer(maxScale: 6, child: Image.network(u)))), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(u, width: 220, fit: BoxFit.cover, loadingBuilder: (c, w, p) => p == null ? w : Container(width: 220, height: 140, color: const Color(0x14FFFFFF), child: const Center(child: CircularProgressIndicator(strokeWidth: 2))), errorBuilder: (_, __, ___) => const Text('الصورة ما اتحمّلتش', style: TextStyle(color: kInk2)))));
    } else if (k == 'file') {
      body = GestureDetector(
        onTap: () { if (mediaUrl(m).isNotEmpty) launchUrl(Uri.parse(mediaUrl(m)), mode: LaunchMode.externalApplication); },
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.insert_drive_file_outlined, color: Th.cream, size: 22),
          const SizedBox(width: 8),
          Flexible(child: Text(ss(m['body']).isEmpty ? 'ملف' : ss(m['body']), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Th.cream, fontSize: 14, decoration: TextDecoration.underline))),
        ]),
      );
    } else {
      final txt = ss(mk['ed']).isNotEmpty ? ss(mk['ed']) : ss(m['body']);
      body = SelectableText(txt, textDirection: dirOf(txt), textAlign: TextAlign.start, style: const TextStyle(color: Th.cream, fontSize: 14.5, height: 1.45));
    }
    final reacts = [ss(mk['rt']), ss(mk['rr'])].where((e) => e.isNotEmpty).toList();
    return KeyedSubtree(key: _keys.putIfAbsent(id, () => GlobalKey()), child: _Swipe(
      onReply: () => deleted ? null : setState(() { _quote = prevOf(m); _editing = ''; }),
      onMenu: () => deleted ? null : _menu(m),
      child: GestureDetector(
        onTap: deleted ? null : () => _react(m),
        onLongPress: deleted ? null : () => _menu(m),
        child: Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
            margin: EdgeInsets.fromLTRB(mine ? 40 : 0, 3, mine ? 0 : 40, reacts.isEmpty ? 3 : 10),
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                decoration: BoxDecoration(color: mine ? const Color(0xE6174D3C) : const Color(0xE61F1F24), borderRadius: BorderRadius.only(topLeft: const Radius.circular(16), topRight: const Radius.circular(16), bottomLeft: Radius.circular(mine ? 16 : 4), bottomRight: Radius.circular(mine ? 4 : 16)), border: Border.all(color: _hl == id ? kAc : kGbd, width: _hl == id ? 2 : 1)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  if (!deleted && ss(m['quote']).isNotEmpty) GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _jumpQuote(m), child: Container(margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(8), border: const Border(left: BorderSide(color: kAc, width: 3))), child: Text(ss(m['quote']), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk2, fontSize: 12)))),
                  body,
                  const SizedBox(height: 3),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (!deleted && ss(mk['ed']).isNotEmpty) const Padding(padding: EdgeInsets.only(right: 6), child: Text('معدّلة', style: TextStyle(color: kInk2, fontSize: 10.5))),
                      Text(hhmm(tOf(m['created_at'])), style: const TextStyle(color: kInk2, fontSize: 10.5)),
                      if (mine && !deleted) ...[const SizedBox(width: 6), _Dots(read: m['read_at'] != null, pending: pend, fail: fail)],
                    ]),
                  ),
                ]),
              ),
              if (reacts.isNotEmpty) Positioned(bottom: -12, left: mine ? null : 10, right: mine ? 10 : null, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), decoration: BoxDecoration(color: const Color(0xFF26262B), borderRadius: BorderRadius.circular(12), border: Border.all(color: kGbd)), child: Row(mainAxisSize: MainAxisSize.min, children: [for (final e in reacts) Emo(e, size: 16)]))),
            ]),
          ),
        ),
      ),
    ));
  }

  Widget _skeleton() => AnimatedBuilder(
        animation: _sk,
        builder: (_, __) => Opacity(
          opacity: .35 + .35 * _sk.value,
          child: ListView(physics: const NeverScrollableScrollPhysics(), padding: const EdgeInsets.all(14), children: [
            for (var i = 0; i < math.min(widget.count, 10); i++) Align(alignment: i.isEven ? Alignment.centerLeft : Alignment.centerRight, child: Container(margin: const EdgeInsets.symmetric(vertical: 5), width: 90.0 + (i * 37) % 150, height: 38.0 + (i % 3) * 14, decoration: BoxDecoration(color: const Color(0x22FFFFFF), borderRadius: BorderRadius.circular(16)))),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final all = [..._msgs, ..._pend].where((m) => _mk['${m['id']}']?['me'] != true).toList();
    _recentAudio = all.where((m) => m['kind'] == 'audio' && m['_p'] != true).toList().reversed.take(4).map((m) => '${m['id']}').toSet();
    final kids = <Widget>[];
    String d0 = '';
    for (final m in all) {
      final d = dayOf(tOf(m['created_at']));
      if (d != d0) {
        d0 = d;
        kids.add(Center(child: Container(margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3), decoration: BoxDecoration(color: const Color(0xE617171A), borderRadius: BorderRadius.circular(99), border: Border.all(color: kGbd)), child: Text(_dayLabel(tOf(m['created_at'])), style: const TextStyle(color: Th.cream, fontSize: 11, fontWeight: FontWeight.w700)))));
      }
      if (_firstUnread != null && m['id'] == _firstUnread) {
        final n = _msgs.where((x) => x['sender'] == 'trainee' && (x['id'] as num) >= _firstUnread!).length;
        kids.add(Center(child: Container(margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4), decoration: BoxDecoration(color: kAc.withOpacity(.18), borderRadius: BorderRadius.circular(99)), child: Text('$n رسالة غير مقروءة', style: const TextStyle(color: kAc, fontSize: 11.5, fontWeight: FontWeight.w800)))));
      }
      kids.add(_bubble(m));
    }
    if (_peer != null) kids.add(_TypingBubble(kind: _peer!));
    Widget field = _reviewPath != null
        ? Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(22), border: Border.all(color: kGbd)),
            child: Row(children: [
              GestureDetector(onTap: _recDiscard, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.delete_outline, color: Color(0xFFF87171), size: 22))),
              GestureDetector(onTap: () => _rvPlay ? _rv.pause() : _rv.play(), child: Container(width: 30, height: 30, decoration: const BoxDecoration(color: kAc, shape: BoxShape.circle), child: Icon(_rvPlay ? Icons.pause : Icons.play_arrow, color: Colors.black, size: 20))),
              const SizedBox(width: 10),
              Text('${_recS ~/ 60}:${(_recS % 60).toString().padLeft(2, '0')}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
              const Spacer(),
              const Text('سمّع قبل ما تبعت', style: TextStyle(color: kInk2, fontSize: 12)),
              const SizedBox(width: 8),
            ]),
          )
        : _recording
            ? Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(color: const Color(0x0DFFFFFF), borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0x55EF4444))),
                child: Row(children: [
                  GestureDetector(onTap: _recDiscard, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.delete_outline, color: Color(0xFFF87171), size: 22))),
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: _recPaused ? kInk2 : const Color(0xFFEF4444), shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Text('${_recS ~/ 60}:${(_recS % 60).toString().padLeft(2, '0')}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  GestureDetector(onTap: _recPause, child: Padding(padding: const EdgeInsets.all(8), child: Icon(_recPaused ? Icons.mic : Icons.pause, color: Th.cream, size: 22))),
                  GestureDetector(onTap: _recFinish, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.stop_circle_outlined, color: Th.cream, size: 24))),
                ]),
              )
            : TextField(controller: _c, textDirection: dirOf(_c.text), textAlign: TextAlign.start, minLines: 1, maxLines: 5, onChanged: (_) { _keyAt = DateTime.now(); setState(() {}); }, style: const TextStyle(color: Th.cream), decoration: InputDecoration(hintText: 'اكتب رسالة…', hintStyle: const TextStyle(color: kInk2), isDense: true, filled: true, fillColor: const Color(0x0DFFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: kGbd)), contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11)));
    final hasText = _c.text.trim().isNotEmpty || _recording || _reviewPath != null;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          toolbarHeight: 84,
          backgroundColor: Colors.black,
          foregroundColor: Th.cream,
          titleSpacing: 18,
          title: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(children: [
              GestureDetector(onTap: () => showProfileCard(context, widget.name, _avatar ?? widget.avatar ?? '', widget.bio, onChange: _changeAvatar), child: Avatar(widget.name, path: _avatar ?? widget.avatar, r: 25)),
              const SizedBox(width: 16),
              Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                if (_peer != null) Text(_peer == 'recording' ? 'بيسجّل صوت…' : 'بيكتب…', style: const TextStyle(color: kAc, fontSize: 12, fontWeight: FontWeight.w600)),
              ])),
            ]),
          ),
        ),
        body: Stack(children: [
          const Positioned.fill(child: _Wallpaper()),
          Column(children: [
            _pinBar(),
            Expanded(child: !_loaded ? (widget.count == 0 ? const SizedBox.shrink() : _skeleton()) : (kids.isEmpty ? const Center(child: Text('مفيش رسايل لسه', style: TextStyle(color: kInk2))) : ListView(controller: _sc, reverse: true, padding: const EdgeInsets.fromLTRB(14, 6, 14, 10), children: kids.reversed.toList()))),
            if (_quote.isNotEmpty || _editing.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                color: const Color(0xEE17171A),
                child: Row(children: [
                  Icon(_editing.isNotEmpty ? Icons.edit_outlined : Icons.reply, size: 16, color: kInk2),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_editing.isNotEmpty ? 'بتعدّل الرسالة' : _quote, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk2, fontSize: 12.5))),
                  GestureDetector(onTap: () => setState(() { _quote = ''; if (_editing.isNotEmpty) { _editing = ''; _c.clear(); } }), child: const Icon(Icons.close, size: 18, color: kInk2)),
                ]),
              ),
            Container(
              color: Colors.black,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 10, 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    if (!_recording && _reviewPath == null) ...[
                      GestureDetector(onTap: _attach, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.attach_file, color: Th.cream, size: 22))),
                      GestureDetector(onTap: _camera, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.photo_camera_outlined, color: Th.cream, size: 22))),
                      GestureDetector(onTap: _recStart, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.mic_none, color: Th.cream, size: 22))),
                    ],
                    Expanded(child: field),
                    const SizedBox(width: 8),
                    GestureDetector(onTap: (_recording || _reviewPath != null) ? _recSend : (hasText ? _send : null), child: Container(width: 44, height: 44, decoration: BoxDecoration(color: hasText ? kAc : const Color(0x22FFFFFF), shape: BoxShape.circle), child: Icon(Icons.send_rounded, color: hasText ? Colors.black : kInk2, size: 20))),
                  ]),
                ),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// WhatsApp-style "typing" bubble made of Thabit's dots: they chase each other and get knocked out of the bubble.
class _TypingBubble extends StatefulWidget {
  final String kind;
  const _TypingBubble({required this.kind});
  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700))..repeat();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(16)),
        child: AnimatedBuilder(
          animation: _a,
          builder: (_, __) {
            if (widget.kind == 'recording') {
              return Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.mic, color: kAc, size: 20),
                const SizedBox(width: 8),
                for (var i = 0; i < 5; i++) Container(width: 3, height: 6 + 12 * (0.5 + 0.5 * math.sin(_a.value * 2 * math.pi + i * 1.1)), margin: const EdgeInsets.symmetric(horizontal: 1.5), decoration: BoxDecoration(color: kAc, borderRadius: BorderRadius.circular(2))),
              ]);
            }
            const w = 54.0;
            return SizedBox(
              width: w,
              height: 16,
              child: ClipRect(
                child: Stack(children: [
                  for (var i = 0; i < 3; i++)
                    Positioned(
                      left: -10 + (w + 12) * Curves.easeInOutCubic.transform(((_a.value + i * 0.09) % 1.0)),
                      top: 3,
                      child: Container(width: 10, height: 10, decoration: BoxDecoration(color: i == 1 ? kAc : Th.cream, shape: BoxShape.circle)),
                    ),
                ]),
              ),
            );
          },
        ),
      ),
    );
  }
}
