import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'dart:io';
import '../api.dart';
import '../theme.dart';
import 'adm.dart';
import 'status.dart';
import 'ui.dart';

const kMockBase = 'https://mohamwd958-max.github.io/portal.github.io/mock.html';

/// Student device & remote-control page: where/what phone, pop-up, voice, question, force-stop, mock share.
class DevicePage extends StatefulWidget {
  final Map<String, dynamic> row;
  const DevicePage({super.key, required this.row});
  @override
  State<DevicePage> createState() => _DevicePageState();
}

class _DevicePageState extends State<DevicePage> {
  List<Map<String, dynamic>> _dev = [], _replies = [], _shares = [];
  bool _loading = true, _busy = false, _recording = false;
  String _err = '';
  Timer? _tm;
  final _rec = AudioRecorder();

  String get _id => '${widget.row['id']}';
  String get _name => ss(widget.row['trainee']);
  bool get _mock => _name.toLowerCase().trim() == 'thabit mock';

  @override
  void initState() {
    super.initState();
    _load();
    _tm = Timer.periodic(const Duration(seconds: 15), (_) => _load());
  }

  @override
  void dispose() {
    _tm?.cancel();
    _rec.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _l(dynamic v) => (v as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        Adm.get('trainee_devices?trainee_id=eq.$_id&order=last_seen.desc&limit=20'),
        Adm.get('trainee_cmds?trainee_id=eq.$_id&kind=eq.ask&order=id.desc&limit=10'),
        if (_mock) Adm.get('mock_shares?trainee_id=eq.$_id&order=created_at.desc&limit=5'),
      ]);
      if (!mounted) return;
      setState(() {
        _dev = _l(r[0]);
        _replies = _l(r[1]);
        if (_mock) _shares = _l(r[2]);
        _loading = false;
        _err = '';
      });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _err = '$e'; });
    }
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  DateTime? _t(dynamic v) => DateTime.tryParse(ss(v))?.toLocal();
  String _ago(dynamic v) {
    final t = _t(v);
    if (t == null) return '—';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 2) return 'أونلاين دلوقتي';
    if (d.inHours < 1) return 'من ${d.inMinutes} دقيقة';
    if (d.inDays < 1) return 'من ${d.inHours} ساعة';
    return 'من ${d.inDays} يوم';
  }

  Future<String?> _ask(String title, String hint, {String ok = 'إرسال'}) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B1F),
        title: Text(title, style: const TextStyle(color: Th.cream, fontSize: 16)),
        content: TextField(controller: c, maxLines: 4, minLines: 2, autofocus: true, style: const TextStyle(color: Th.cream), decoration: InputDecoration(hintText: hint)),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: Text(ok))],
      ),
    );
  }

  Future<void> _cmd(String kind, String body, {String? media}) async {
    setState(() => _busy = true);
    try {
      await Adm.post('trainee_cmds', {'trainee_id': _id, 'kind': kind, 'body': body.isEmpty ? null : body, 'media_path': media});
      _toast('اتبعت ✓ (هتظهر عنده في خلال ثواني لو فاتح الصفحة)');
    } catch (e) {
      _toast('$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _popup() async {
    final t = await _ask('رسالة على شاشة $_name', 'اكتب الرسالة…');
    if (t != null && t.isNotEmpty) _cmd('popup', t);
  }

  Future<void> _question() async {
    final t = await _ask('سؤال لـ $_name', 'اكتب السؤال…');
    if (t != null && t.isNotEmpty) {
      await _cmd('ask', t);
      _load();
    }
  }

  Future<void> _voice() async {
    if (_recording) {
      final p = await _rec.stop();
      setState(() => _recording = false);
      if (p == null) return;
      setState(() => _busy = true);
      try {
        final path = '$kStatusFolder/${DateTime.now().millisecondsSinceEpoch}-${randTag()}.m4a';
        final r = await http.post(Uri.parse('$sbUrl/storage/v1/object/messenger/$path'), headers: {'apikey': sbKey, 'Authorization': 'Bearer $sbKey', 'Content-Type': 'audio/mp4'}, body: await File(p).readAsBytes());
        if (r.statusCode >= 300) throw Exception('الرفع فشل (${r.statusCode})');
        await _cmd('voice', '', media: path);
      } catch (e) {
        _toast('$e');
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    if (!await _rec.hasPermission()) return _toast('اسمح للمايك عشان تسجّل');
    final dir = await getTemporaryDirectory();
    await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 32000, sampleRate: 22050, numChannels: 1), path: '${dir.path}/cmd-${DateTime.now().millisecondsSinceEpoch}.m4a');
    setState(() => _recording = true);
  }

  Future<void> _stop([String? dev]) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B1F),
        title: const Text('إيقاف إجباري', style: TextStyle(color: Th.cream)),
        content: Text(dev != null ? 'هيتم طرد $_name من الجهاز ده بس. باقي أجهزته مش هتتأثر.' : 'هيتم طرد $_name من كل الأجهزة فورًا${_mock ? ' وإلغاء كل لينكات الـMock' : ''}. هيحتاج يسجّل دخول من جديد.', style: const TextStyle(color: kInk2)),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('إيقاف', style: TextStyle(color: Color(0xFFF87171))))],
      ),
    );
    if (ok != true) return;
    try {
      final n = await Adm.rpc('admin_force_stop', {'p_trainee': _id, if (dev != null) 'p_device': dev});
      _toast('اتوقف ✓ ($n جلسة اتقفلت)');
      _load();
    } catch (e) {
      _toast('$e');
    }
  }

  Future<void> _share() async {
    try {
      final r = await Adm.rpc('admin_mock_share_create');
      final link = '$kMockBase?c=${r['code']}';
      await Clipboard.setData(ClipboardData(text: link));
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          backgroundColor: const Color(0xFF1B1B1F),
          title: const Text('لينك Mock (اتنسخ ✓)', style: TextStyle(color: Th.cream, fontSize: 16)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SelectableText(link, textDirection: TextDirection.ltr, style: const TextStyle(color: kAc, fontSize: 13)),
            const SizedBox(height: 10),
            const Text('مرة واحدة: أول جهاز يفتحه بس هو اللي يدخل، وأي جهاز تاني يشوف "Can\'t be used by more than one user". بينتهي بعد 24 ساعة من إنشائه حتى لو ما اتفتحش.', style: TextStyle(color: kInk2, fontSize: 12.5, height: 1.6)),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('تمام'))],
        ),
      );
      _load();
    } catch (e) {
      _toast('$e');
    }
  }

  Widget _btn(IconData i, String t, VoidCallback f, {Color? c}) => GestureDetector(
        onTap: _busy ? null : f,
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11), decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: kGbd)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 18, color: c ?? Th.cream), const SizedBox(width: 8), Text(t, style: TextStyle(color: c ?? Th.cream, fontWeight: FontWeight.w700, fontSize: 13.5))])),
      );

  String _kind(Map d) {
    final u = '${ss(d['ua'])} ${ss(d['os'])} ${ss(d['model'])}'.toLowerCase();
    if (u.contains('ipad') || u.contains('tablet')) return 'تابلت';
    if (u.contains('iphone') || u.contains('android') || u.contains('mobile')) return 'تليفون';
    if (u.contains('windows') || u.contains('mac') || u.contains('linux') || u.contains('cros')) return 'كمبيوتر';
    return '';
  }

  Widget _devCard(Map<String, dynamic> d) {
    final online = DateTime.now().difference(_t(d['last_seen']) ?? DateTime(2000)).inMinutes < 2;
    final place = [ss(d['city']), ss(d['country'])].where((x) => x.isNotEmpty).join('، ');
    Widget ln(String k, String v) => v.isEmpty ? const SizedBox() : Padding(padding: const EdgeInsets.only(top: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 78, child: Text(k, style: const TextStyle(color: kInk2, fontSize: 12.5))), Expanded(child: Text(v, textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: const TextStyle(color: Th.cream, fontSize: 13)))]));
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: online ? kAc : kGbd)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.smartphone, color: online ? kAc : kInk2, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(ss(d['model']).isEmpty ? 'الموديل مخبّي (المتصفح ما بيقولوش)' : ss(d['model']), textDirection: TextDirection.ltr, textAlign: TextAlign.left, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800))),
          Text(_ago(d['last_seen']), style: TextStyle(color: online ? kAc : kInk2, fontSize: 12)),
        ]),
        ln('النظام', ss(d['os'])),
        ln('المتصفح', ss(d['browser'])),
        ln('النوع', _kind(d)),
        ln('المكان', place.isEmpty ? '' : place),
        _Geo(ip: ss(d['ip'])),
        ln('المنطقة', ss(d['tz'])),
        ln('IP', ss(d['ip'])),
        ln('الشاشة', ss(d['screen'])),
        ln('أول ظهور', ss(d['first_seen']).split('T').first),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => _stop(ss(d['device_id'])), icon: const Icon(Icons.block, size: 16, color: Color(0xFFF87171)), label: const Text('إيقاف إجباري للجهاز ده', style: TextStyle(color: Color(0xFFF87171), fontSize: 12.5)))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(14), children: [
              if (_err.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_err, style: const TextStyle(color: Color(0xFFF87171), fontSize: 12))),
              const Text('التحكم', style: TextStyle(color: kInk2, fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _btn(Icons.chat_bubble_outline, 'رسالة على الشاشة', _popup),
                _btn(_recording ? Icons.stop_circle : Icons.mic_none, _recording ? 'إيقاف وإرسال' : 'رسالة صوتية (تشتغل لوحدها)', _voice, c: _recording ? const Color(0xFFF87171) : null),
                if (_mock) _btn(Icons.share, 'Share', _share, c: kAc),
              ]),
              const SizedBox(height: 6),
              const Hint('المكالمة الحية بالمايك المفتوح محتاجة WebRTC وهتتضاف في مرحلة لاحقة. الأوامر بتوصله لو صفحته مفتوحة (بتتشيك كل 6 ثواني).'),
              const SizedBox(height: 14),
              const Text('الأجهزة والمكان', style: TextStyle(color: kInk2, fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              if (_dev.isEmpty) const Hint('لسه ما سجّلش أي جهاز. بيتسجّل أول ما الطالب يفتح صفحته بعد التحديث.') else ..._dev.map(_devCard),
              if (_replies.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text('ردوده على أسئلتك', style: TextStyle(color: kInk2, fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                for (final q in _replies)
                  Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: kGbd)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('س: ${ss(q['body'])}', style: const TextStyle(color: kInk2, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(ss(q['reply']).isEmpty ? (q['delivered_at'] == null ? '… لسه ما وصلش' : '… وصل ومارَدّش لسه') : 'ج: ${ss(q['reply'])}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700)),
                  ])),
              ],
              if (_mock && _shares.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text('لينكات الـMock', style: TextStyle(color: kInk2, fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                for (final s in _shares)
                  Builder(builder: (_) {
                    final exp = (_t(s['expires_at']) ?? DateTime(2000)).isBefore(DateTime.now()), rev = s['revoked_at'] != null, used = s['device_id'] != null;
                    final st = rev ? 'متلغي' : exp ? 'منتهي' : used ? 'مستخدم (جهاز واحد)' : 'لسه ما اتفتحش';
                    return Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('• ${ss(s['created_at']).split('.').first.replaceAll('T', ' ')} — $st', style: const TextStyle(color: Th.cream, fontSize: 13)));
                  }),
              ],
            ]),
    );
  }
}

/// Finer place from the IP (governorate/city + ISP) — approximate by nature, it follows the internet provider's exit point.
class _Geo extends StatelessWidget {
  final String ip;
  const _Geo({required this.ip});
  Future<Map?> _f() async {
    if (ip.isEmpty) return null;
    try {
      final r = await http.get(Uri.parse('https://ipwho.is/$ip?lang=en')).timeout(const Duration(seconds: 6));
      final j = jsonDecode(r.body) as Map;
      return j['success'] == true ? j : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map?>(
        future: _f(),
        builder: (c, sn) {
          final j = sn.data;
          if (j == null) return const SizedBox();
          Widget ln(String k, String v) => v.isEmpty ? const SizedBox() : Padding(padding: const EdgeInsets.only(top: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 78, child: Text(k, style: const TextStyle(color: kInk2, fontSize: 12.5))), Expanded(child: Text(v, style: const TextStyle(color: Th.cream, fontSize: 12.5)))]));
          final conn = (j['connection'] as Map?) ?? {};
          return Column(children: [
            ln('المحافظة', [ss(j['region']), ss(j['city'])].where((x) => x.isNotEmpty).join(' · ')),
            ln('الشبكة', ss(conn['isp'])),
          ]);
        },
      );
}
