import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'strings.dart';
import 'theme.dart';

/// Build number baked in by CI (--dart-define=BUILD_NUMBER=...). 0 when run locally.
const int kBuild = int.fromEnvironment('BUILD_NUMBER', defaultValue: 0);
const _repo = 'mohamwd958-max/thabit_app';

/// Android only: asks GitHub for the latest release; if it is newer than this build, offers to update in place.
Future<void> checkForUpdate(BuildContext context) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android || kBuild == 0) return;
  try {
    final r = await http.get(Uri.parse('https://api.github.com/repos/$_repo/releases/latest'), headers: {'Accept': 'application/vnd.github+json'});
    if (r.statusCode != 200) return;
    final d = jsonDecode(r.body) as Map<String, dynamic>;
    final tag = (d['tag_name'] as String?) ?? '';
    final n = int.tryParse(tag.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    if (n <= kBuild) return;
    String url = '';
    for (final a in (d['assets'] as List? ?? [])) {
      if (a is Map && (a['name'] as String? ?? '').endsWith('.apk')) url = a['browser_download_url'] as String? ?? '';
    }
    if (url.isEmpty || !context.mounted) return;
    await showDialog<void>(context: context, barrierDismissible: false, builder: (_) => _UpdateDialog(url: url, n: n));
  } catch (_) {}
}

class _UpdateDialog extends StatefulWidget {
  final String url;
  final int n;
  const _UpdateDialog({required this.url, required this.n});
  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _go = false;
  String _msg = '';
  int _pct = 0;

  void _start() {
    setState(() {
      _go = true;
      _msg = '';
    });
    try {
      OtaUpdate().execute(widget.url, destinationFilename: 'thabit.apk').listen((e) {
        if (!mounted) return;
        setState(() {
          if (e.status == OtaStatus.DOWNLOADING) {
            _pct = int.tryParse(e.value ?? '0') ?? 0;
          } else if (e.status == OtaStatus.INSTALLING) {
            _msg = t('upd_installing');
          } else if (e.status != OtaStatus.DOWNLOADING) {
            _msg = t('upd_fail');
            _go = false;
          }
        });
      }, onError: (_) {
        if (mounted) setState(() {
          _msg = t('upd_fail');
          _go = false;
        });
      });
    } catch (_) {
      setState(() {
        _msg = t('upd_fail');
        _go = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF17171A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(t('upd_title'), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('upd_body'), style: const TextStyle(color: Th.muted)),
        if (_go) ...[
          const SizedBox(height: 16),
          LinearProgressIndicator(value: _pct > 0 ? _pct / 100 : null, color: Th.cream, backgroundColor: Th.line2),
          const SizedBox(height: 8),
          Text(_msg.isEmpty ? '$_pct%' : _msg, style: const TextStyle(color: Th.cream)),
        ],
        if (!_go && _msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_msg, style: const TextStyle(color: Color(0xFFFF8A8A)))),
      ]),
      actions: [
        if (!_go) TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('upd_later'), style: const TextStyle(color: Th.muted))),
        if (!_go) FilledButton(onPressed: _start, style: FilledButton.styleFrom(minimumSize: const Size(120, 44)), child: Text(t('upd_now'))),
      ],
    );
  }
}
