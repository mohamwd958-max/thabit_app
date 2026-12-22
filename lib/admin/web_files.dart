import 'package:file_picker/file_picker.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// Lets <input type="file"> inside an app WebView open the phone's file/photo picker
/// (Android WebView does nothing by itself, so uploads silently did nothing).
Future<void> attachFilePicker(WebViewController c) async {
  final p = c.platform;
  if (p is AndroidWebViewController) {
    await p.setOnShowFileSelector((params) async {
      final multi = params.mode == FileSelectorMode.openMultiple;
      final r = await FilePicker.platform.pickFiles(type: FileType.any, allowMultiple: multi);
      if (r == null) return <String>[];
      return [for (final f in r.files) if (f.path != null) Uri.file(f.path!).toString()];
    });
  }
}
