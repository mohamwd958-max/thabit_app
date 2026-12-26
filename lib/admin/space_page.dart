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

  Future<Map<String, String>?> _links() async {
    try {
      final r = await Adm.rpc('admin_space_trainee_share', {'p_trainee_id': widget.tid});
      if (r is Map) return {'view': '${_kSite}board.html?l=${r['view']}', 'owner': '${_kSite}board.html?l=${r['view']}#k=${r['owner']}'};
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر إنشاء الرابط: $e')));
    }
    return null;
  }

  Future<void> _shareSheet() async {
    final l = await _links();
    if (l == null || !mounted) return;
    Widget row(String title, String sub, String url, {bool warn = false}) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: warn ? const Color(0xFFFFF4E5) : const Color(0xFFF3F5F4), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Colors.black)),
            const SizedBox(height: 2),
            Text(sub, style: const TextStyle(fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: OutlinedButton.icon(
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('نسخ'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: url));
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخ ✓')));
                },
              )),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(
                icon: const Icon(Icons.chat, size: 16, color: Color(0xFF25D366)),
                label: const Text('واتساب'),
                onPressed: () async {
                  final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent('مساحة ${widget.name}:\n$url')}');
                  try { await launchUrl(uri, mode: LaunchMode.externalApplication); } catch (_) {}
                },
              )),
            ]),
          ]),
        );
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('مشاركة المساحة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: Colors.black)),
            const SizedBox(height: 12),
            row('عرض فقط', 'للطالب أو أي حد: يشوف بس. التعديل بالقلم وlogin.', l['view']!),
            row('تعديل كامل', 'رابطك الشخصي: تعدّل من أي جهاز من غير login. متبعتوش لحد.', l['owner']!, warn: true),
            const Text('الرابط ثابت ومش بيخلص مدته.', style: TextStyle(fontSize: 11, color: Colors.black45)),
          ]),
        ),
      ),
    );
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
              if (_link.isNotEmpty) _round(Icons.share, _shareSheet),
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
