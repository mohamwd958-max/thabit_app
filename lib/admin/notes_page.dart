import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import '../api.dart';
import 'device_page.dart' show kMockBase;
import '../theme.dart';
import 'ui.dart';
import 'dev_log_page.dart';

/// Notes + Dev log together as two tabs (Dev log used to be its own standalone sidebar item).
class NotesAndDevLogPage extends StatelessWidget {
  const NotesAndDevLogPage({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Column(children: [
          const TabBar(labelColor: Th.cream, unselectedLabelColor: kInk2, indicatorColor: kAc, tabs: [Tab(text: 'Notes'), Tab(text: 'Dev log')]),
          const Expanded(child: TabBarView(children: [NotesPage(), DevLogPage()])),
        ]),
      );
}

/// Personal notes: the same note editor as the website (pages, pen, pictures, voice) running inside the app.
/// The page gets the staff session in the URL fragment (never sent to a server) and saves to the admin_notes table.
class NotesPage extends StatefulWidget {
  const NotesPage({super.key});
  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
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
    final base = kMockBase.replaceFirst('mock.html', 'notes.html');
    final url = '$base#u=${Uri.encodeComponent(sbUrl)}&k=${Uri.encodeComponent(sbKey)}&t=${Uri.encodeComponent(s.access)}';
    final c = WebViewController(
      onPermissionRequest: webviewGrantPermission,
    )
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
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
    return Stack(children: [WebViewWidget(controller: _c!), if (_load) const Center(child: CircularProgressIndicator(color: kAc))]);
  }
}
