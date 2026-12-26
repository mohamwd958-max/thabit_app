import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../api.dart';
import '../theme.dart';
import 'adm.dart';
import 'web_files.dart';
import 'ui.dart';

const _kSite = 'https://mohamwd958-max.github.io/portal.github.io/';

/// "Space" tab entry: choose between the trainer's own space (stub for now — nothing
/// wired yet on purpose) and a trainee's space (live, with a 24h shareable link).
class SpaceChoicePage extends StatelessWidget {
  const SpaceChoicePage({super.key});

  Widget _card(BuildContext ctx, String title, String sub, IconData ic, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(border: Border.all(color: kGbd), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: kAc.withOpacity(.15), borderRadius: BorderRadius.circular(12)), child: Icon(ic, color: kAc)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 14.5)),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(color: kInk2, fontSize: 12)),
              ]),
            ),
            const Icon(Icons.chevron_left, color: kInk2),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _card(context, 'مساحتك انت', 'لوحتك الخاصة', Icons.person_outline, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _YourSpaceStub()))),
        _card(context, 'مساحة لمتدرب', 'افتح مساحة أي متدرب وشاركها برابط مؤقت', Icons.groups_outlined, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _TraineePicker()))),
      ]),
    );
  }
}

class _YourSpaceStub extends StatefulWidget {
  const _YourSpaceStub();
  @override
  State<_YourSpaceStub> createState() => _YourSpaceState();
}

class _YourSpaceState extends State<_YourSpaceStub> {
  WebViewController? _c;
  String _err = '';
  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    final s = await StaffStore.load();
    if (s == null) {
      if (mounted) setState(() => _err = 'الجلسة انتهت، سجّل دخول تاني.');
      return;
    }
    final url = '${_kSite}board.html#u=${Uri.encodeComponent(sbUrl)}&k=${Uri.encodeComponent(sbKey)}&t=${Uri.encodeComponent(s.access)}';
    final c = WebViewController(onPermissionRequest: webviewGrantPermission)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..loadRequest(Uri.parse(url));
    attachFilePicker(c);
    if (mounted) setState(() => _c = c);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Stack(children: [
            if (_c != null) WebViewWidget(controller: _c!) else Center(child: _err.isEmpty ? const CircularProgressIndicator() : Text(_err, style: const TextStyle(color: Colors.black))),
            Positioned(top: 8, left: 8, child: GestureDetector(onTap: () => Navigator.pop(context), child: Container(width: 36, height: 36, alignment: Alignment.center, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 6)]), child: const Icon(Icons.close, size: 18, color: Colors.black87)))),
          ]),
        ),
      );
}

class _TraineePicker extends StatefulWidget {
  const _TraineePicker();
  @override
  State<_TraineePicker> createState() => _TraineePickerState();
}

class _TraineePickerState extends State<_TraineePicker> {
  List<Map<String, dynamic>> _all = [];
  String _q = '';
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await Adm.all('basic_info?select=id,trainee&order=trainee.asc');
      if (!mounted) return;
      setState(() { _all = rows.cast<Map<String, dynamic>>(); _loaded = true; });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _q.isEmpty ? _all : _all.where((r) => ss(r['trainee']).toLowerCase().contains(_q.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('اختار متدرب')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            style: const TextStyle(color: Th.cream),
            onChanged: (v) => setState(() => _q = v),
            decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search, size: 18), hintText: 'دور على اسم...', hintStyle: TextStyle(color: kInk2), border: OutlineInputBorder(borderSide: BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: kGbd))),
          ),
        ),
        Expanded(
          child: !_loaded
              ? const Center(child: CircularProgressIndicator(color: Th.ink))
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) => ListTile(
                    title: Text(ss(list[i]['trainee']), style: const TextStyle(color: Th.cream)),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TraineeSpacePage(tid: ss(list[i]['id']), name: ss(list[i]['trainee'])))),
                  ),
                ),
        ),
      ]),
    );
  }
}

/// A trainee's live Space, opened right here (full-bleed) via a freshly minted 24h
/// session token — the exact same board the trainee uses themselves, so anything drawn
/// here saves straight into their own space. The same link can be copied/shared to open
/// the identical board, full-screen, in any outside browser — no app, no login needed —
/// for the next 24 hours.
class TraineeSpacePage extends StatefulWidget {
  final String tid, name;
  const TraineeSpacePage({super.key, required this.tid, required this.name});
  @override
  State<TraineeSpacePage> createState() => _TraineeSpacePageState();
}

class _TraineeSpacePageState extends State<TraineeSpacePage> {
  WebViewController? _c;
  String _link = '';
  String _share = ''; // preview-only link (pen + login to edit)
  String _expires = '';
  String _err = '';

  @override
  void initState() {
    super.initState();
    _mint();
  }

  Future<void> _mint() async {
    try {
      // the app opens the board as the trainer (staff session): pen/mic grants, who's inside, links panel all work
      await Adm.rpc('admin_space_trainee_board', {'p_trainee_id': widget.tid});
      final st = await StaffStore.load();
      if (st == null) throw Exception('الجلسة انتهت، سجّل دخول تاني');
      try { await AudioRecorder().hasPermission(); } catch (_) {} // asks Android for the mic once
      _link = '${_kSite}board.html?b=${Uri.encodeComponent('${widget.tid}~main')}#u=${Uri.encodeComponent(sbUrl)}&k=${Uri.encodeComponent(sbKey)}&t=${Uri.encodeComponent(st.access)}';
      final c = WebViewController(onPermissionRequest: webviewGrantPermission)
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.white)
        ..loadRequest(Uri.parse(_link));
      attachFilePicker(c);
      if (!mounted) return;
      setState(() => _c = c);
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  /// a fresh preview link, made only when asked (so the Links tab isn't flooded)
  Future<void> _ensureShare() async {
    try {
      final t = await Adm.rpc('admin_space_trainee_link', {'p_trainee_id': widget.tid});
      final tk = t is String ? t : ss(t);
      if (tk.isNotEmpty) _share = '${_kSite}board.html?l=$tk';
    } catch (_) {}
  }

  Future<void> _copyLink() async {
    await _ensureShare();
    if (_share.isEmpty) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر إنشاء رابط المشاركة'))); return; }
    await Clipboard.setData(ClipboardData(text: _share));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخ رابط العرض ✓ (preview بس، التعديل بالقلم)')));
  }

  Future<void> _waLink() async {
    await _ensureShare();
    if (_share.isEmpty) return;
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent('مساحة ${widget.name}:\n$_share')}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(children: [
          if (_c != null) WebViewWidget(controller: _c!) else if (_err.isNotEmpty) Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('تعذّر فتح المساحة: $_err', style: const TextStyle(color: Colors.black), textAlign: TextAlign.center))) else const Center(child: CircularProgressIndicator()),
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Row(children: [
              _round(Icons.close, () => Navigator.pop(context)),
              const Spacer(),
              if (_link.isNotEmpty) ...[
                _round(Icons.link, _copyLink),
                const SizedBox(width: 6),
                _round(Icons.chat, _waLink, color: const Color(0xFF25D366)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _round(IconData ic, VoidCallback onTap, {Color color = Colors.black87}) => GestureDetector(
        onTap: onTap,
        child: Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)]), child: Icon(ic, size: 18, color: color)),
      );
}
