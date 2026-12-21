import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import '../api.dart';
import 'device_page.dart' show kMockBase;
import '../theme.dart';
import 'ui.dart';

/// Space: two options — my own space, or a student's space. Both open the website's board (same drawing engine)
/// inside the app, signed in with the staff session (passed in the URL fragment, never sent to a server).
/// From the board's Share button the admin makes a link; anyone opening it gets a preview only.
class SpacePage extends StatefulWidget {
  const SpacePage({super.key});
  @override
  State<SpacePage> createState() => _SpacePageState();
}

class _SpacePageState extends State<SpacePage> {
  String? _tid; // null = choose; '' = my space; else student id
  List<Map<String, dynamic>> _students = [];
  bool _pick = false, _busy = false;
  String _err = '';

  Future<void> _loadStudents() async {
    setState(() => _busy = true);
    final s = await StaffStore.load();
    if (s == null) {
      setState(() { _err = 'الجلسة انتهت، سجّل دخول تاني.'; _busy = false; });
      return;
    }
    final l = await adminStudents(s.access);
    if (mounted) setState(() { _students = l; _pick = true; _busy = false; });
  }

  Widget _card(IconData ic, String t, String sub, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(18), border: Border.all(color: kGbd)),
          child: Row(children: [
            Icon(ic, color: Th.cream, size: 28),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 3),
              Text(sub, style: const TextStyle(color: kInk2, fontSize: 12.5)),
            ])),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_tid != null) return _SpaceBoard(tid: _tid!, onBack: () => setState(() { _tid = null; _pick = false; }));
    if (_pick) {
      return Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
          child: Row(children: [
            IconButton(onPressed: () => setState(() => _pick = false), icon: const Icon(Icons.arrow_back, color: Th.cream)),
            const Text('اختار الطالب', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
          ]),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _students.length,
            itemBuilder: (_, i) {
              final s = _students[i];
              return ListTile(
                title: Text('${s['trainee'] ?? ''}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right, color: kInk2),
                onTap: () => setState(() => _tid = '${s['id']}'),
              );
            },
          ),
        ),
      ]);
    }
    return ListView(children: [
      const SizedBox(height: 10),
      _card(Icons.person_outline, 'مساحتي', 'لوحتي أنا، أرسم وأكتب براحتي', () => setState(() => _tid = '')),
      _card(Icons.groups_outlined, 'مساحة طالب', 'افتح مساحة طالب وعدّل فيها', _busy ? () {} : _loadStudents),
      if (_err.isNotEmpty) Padding(padding: const EdgeInsets.all(18), child: Text(_err, style: const TextStyle(color: kInk2))),
    ]);
  }
}

class _SpaceBoard extends StatefulWidget {
  final String tid;
  final VoidCallback onBack;
  const _SpaceBoard({required this.tid, required this.onBack});
  @override
  State<_SpaceBoard> createState() => _SpaceBoardState();
}

class _SpaceBoardState extends State<_SpaceBoard> {
  WebViewController? _c;
  String _err = '';
  bool _load = true;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final s = await StaffStore.load();
    if (s == null) {
      setState(() => _err = 'الجلسة انتهت، سجّل دخول تاني.');
      return;
    }
    final base = kMockBase.replaceFirst('mock.html', 'board.html');
    final tid = widget.tid.isEmpty ? '' : '&tid=${Uri.encodeComponent(widget.tid)}';
    final url = '$base#u=${Uri.encodeComponent(sbUrl)}&k=${Uri.encodeComponent(sbKey)}&t=${Uri.encodeComponent(s.access)}$tid';
    final c = WebViewController(onPermissionRequest: (r) => r.grant())
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) => mounted ? setState(() => _load = false) : null))
      ..loadRequest(Uri.parse(url));
    final p = c.platform;
    if (p is AndroidWebViewController) {
      await p.setOnShowFileSelector((params) async {
        final multi = params.mode == FileSelectorMode.openMultiple;
        final r = await FilePicker.platform.pickFiles(type: FileType.image, allowMultiple: multi);
        if (r == null) return <String>[];
        return [for (final f in r.files) if (f.path != null) Uri.file(f.path!).toString()];
      });
    }
    if (mounted) setState(() => _c = c);
  }

  @override
  Widget build(BuildContext context) {
    if (_err.isNotEmpty) return Center(child: Text(_err, style: const TextStyle(color: kInk2)));
    if (_c == null) return const Center(child: CircularProgressIndicator(color: kAc));
    return Stack(children: [
      WebViewWidget(controller: _c!),
      if (_load) const Center(child: CircularProgressIndicator(color: kAc)),
      Positioned(left: 6, bottom: 6, child: GestureDetector(
        onTap: widget.onBack,
        child: Container(width: 34, height: 34, decoration: const BoxDecoration(color: Color(0xCC000000), shape: BoxShape.circle), child: const Icon(Icons.arrow_back, color: Colors.white, size: 18)),
      )),
    ]);
  }
}
