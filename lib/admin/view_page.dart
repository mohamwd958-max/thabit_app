import 'web_files.dart';
import 'package:flutter/material.dart';
import 'profile.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

/// The student's own page, read-only (the site's viewguard blocks every write), shown inside the app.
class ViewPage extends StatefulWidget {
  final String url, name, tid;
  const ViewPage({super.key, required this.url, required this.name, this.tid = ''});
  @override
  State<ViewPage> createState() => _ViewPageState();
}

class _ViewPageState extends State<ViewPage> {
  late final WebViewController _c;
  bool _load = true;
  String _cv = 'old';

  Future<void> _setView(String v) async {
    try {
      await Adm.upsert('cur_settings?on_conflict=trainee_id', {'trainee_id': widget.tid, 'compass_view': v, 'updated_at': DateTime.now().toUtc().toIso8601String()});
      if (mounted) setState(() => _cv = v);
      _c.reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.tid.isNotEmpty) Adm.get('cur_settings?select=compass_view&trainee_id=eq.${widget.tid}').then((r) { if (r is List && r.isNotEmpty && mounted) setState(() => _cv = '${r[0]['compass_view'] ?? 'old'}'); }).catchError((_) {});
    _c = WebViewController(onPermissionRequest: webviewGrantPermission)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) => mounted ? setState(() => _load = false) : null))
      ..loadRequest(Uri.parse(widget.url));
    attachFilePicker(_c);
  }

  Future<void> _editCur() async {
    try {
      final r = await Adm.get('basic_info?select=*&id=eq.${widget.tid}&limit=1') as List;
      if (r.isEmpty || !mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(row: Map<String, dynamic>.from(r.first as Map), initialTab: 'cur')));
      _c.reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(titleSpacing: 0, title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(widget.name.trim().isEmpty ? 'طالب' : widget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)), const Text('View', style: TextStyle(fontSize: 11, color: Color(0x99ECE8DF)))]), actions: [if (widget.tid.isNotEmpty) TextButton(onPressed: () => _setView(_cv == 'new' ? 'old' : 'new'), child: Text(_cv == 'new' ? 'جديدة' : 'قديمة', style: const TextStyle(color: kAc, fontSize: 12))), if (widget.tid.isNotEmpty) IconButton(tooltip: 'تعديل المنهج', onPressed: _editCur, icon: const Icon(Icons.edit_note)), IconButton(onPressed: () => _c.reload(), icon: const Icon(Icons.refresh))]),
        body: Stack(children: [WebViewWidget(controller: _c), if (_load) const Center(child: CircularProgressIndicator(color: kAc))]),
      );
}
