import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../theme.dart';
import 'ui.dart';

/// The student's own page, read-only (the site's viewguard blocks every write), shown inside the app.
class ViewPage extends StatefulWidget {
  final String url, name;
  const ViewPage({super.key, required this.url, required this.name});
  @override
  State<ViewPage> createState() => _ViewPageState();
}

class _ViewPageState extends State<ViewPage> {
  late final WebViewController _c;
  bool _load = true;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) => mounted ? setState(() => _load = false) : null))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('View · ${widget.name}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)), actions: [IconButton(onPressed: () => _c.reload(), icon: const Icon(Icons.refresh))]),
        body: Stack(children: [WebViewWidget(controller: _c), if (_load) const Center(child: CircularProgressIndicator(color: kAc))]),
      );
}
