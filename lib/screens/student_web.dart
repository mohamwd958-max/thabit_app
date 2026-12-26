import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import '../admin/ui.dart' show webviewGrantPermission;

const kSite = 'https://mohamwd958-max.github.io/portal.github.io/';

/// The student's real app: the same pages the website shows after login (dashboard, compass, messenger, space ...),
/// opened inside the native shell with the student's own session, so every feature works exactly as on the web.
class StudentWeb extends StatefulWidget {
  final String token;
  final Map<String, dynamic> profile;
  final String feature; // opens this feature directly (compass, feed, space ...)
  final String statusToken; // set when the account is paused/closed: opens the status page instead
  final Future<void> Function() onLogout;
  const StudentWeb({super.key, this.token = '', this.profile = const {}, this.statusToken = '', this.feature = '', required this.onLogout});
  @override
  State<StudentWeb> createState() => _StudentWebState();
}

class _StudentWebState extends State<StudentWeb> {
  late final WebViewController _c;
  bool _load = true, _seeded = false, _out = false;

  String get _target => widget.statusToken.isNotEmpty ? '${kSite}status.html' : widget.feature.isNotEmpty ? '${kSite}home.html#open=${widget.feature}' : '${kSite}index.html';

  @override
  void initState() {
    super.initState();
    _c = WebViewController(onPermissionRequest: webviewGrantPermission)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (req) {
          final u = Uri.tryParse(req.url);
          if (u == null) return NavigationDecision.navigate;
          if (u.scheme == 'http' || u.scheme == 'https') {
            if (u.host.endsWith('github.io') || u.host.endsWith('supabase.co') || u.host.endsWith('gstatic.com') || u.host.endsWith('googleapis.com')) return NavigationDecision.navigate;
            launchUrl(u, mode: LaunchMode.externalApplication);
            return NavigationDecision.prevent;
          }
          if (u.scheme == 'about' || u.scheme == 'blob' || u.scheme == 'data') return NavigationDecision.navigate;
          launchUrl(u, mode: LaunchMode.externalApplication);
          return NavigationDecision.prevent;
        },
        onPageFinished: (url) async {
          if (!_seeded) {
            _seeded = true;
            final js = widget.statusToken.isNotEmpty
                ? "localStorage.setItem('thabit_status_token',${jsonEncode(widget.statusToken)});"
                : "localStorage.setItem('thabit_trainee_token',${jsonEncode(widget.token)});localStorage.setItem('currentTrainee',${jsonEncode(jsonEncode(widget.profile))});localStorage.setItem('thMember',JSON.stringify({route:'dashboard.html',username:''}));";
            try {
              await _c.runJavaScript(js);
            } catch (_) {}
            await _c.loadRequest(Uri.parse(_target));
            return;
          }
          if (mounted) setState(() => _load = false);
          // the site's own sign-out clears its session and lands on the login pages: mirror that here
          if (widget.statusToken.isEmpty && !_out && RegExp(r'/(index|landing)\.html|/portal\.github\.io/?$').hasMatch(url)) {
            try {
              final r = await _c.runJavaScriptReturningResult("localStorage.getItem('thabit_trainee_token')||''");
              final s = '$r'.replaceAll('"', '');
              if (s.isEmpty || s == 'null') {
                _out = true;
                await widget.onLogout();
              }
            } catch (_) {}
          } else if (widget.statusToken.isNotEmpty && RegExp(r'/(index|landing)\.html').hasMatch(url)) {
            _out = true;
            await widget.onLogout();
          }
        },
      ))
      ..loadRequest(Uri.parse('${kSite}assets/thabit-broken.png'));
    final p = _c.platform;
    if (p is AndroidWebViewController) {
      p.setOnShowFileSelector((params) async {
        final multi = params.mode == FileSelectorMode.openMultiple;
        final r = await FilePicker.platform.pickFiles(type: FileType.any, allowMultiple: multi);
        if (r == null) return <String>[];
        return [for (final f in r.files) if (f.path != null) Uri.file(f.path!).toString()];
      });
      p.setMediaPlaybackRequiresUserGesture(false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          if (await _c.canGoBack()) {
            await _c.goBack();
          } else {
            SystemNavigator.pop();
          }
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(child: Stack(children: [WebViewWidget(controller: _c), if (_load) const Center(child: CircularProgressIndicator(color: Colors.white))])),
        ),
      );
}
