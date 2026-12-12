import 'dart:ui';
import 'dart:async';
import 'admin/island.dart';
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

class UpdateInfo {
  final String url;
  final int n;
  const UpdateInfo(this.url, this.n);
}

/// Non-null when a newer build exists. Shown as a tiny badge; never forced.
final ValueNotifier<UpdateInfo?> updateAvailable = ValueNotifier(null);
final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
bool _dialogOpen = false;

/// Android only: asks GitHub for the latest release and remembers it if newer than this build.
Future<void> refreshUpdate() async {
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
    if (url.isNotEmpty) updateAvailable.value = UpdateInfo(url, n);
  } catch (_) {}
}

/// Opens the update choice (Update / Later / Not interested). Dismissing it changes nothing.
Future<void> showUpdatePrompt() async {
  final u = updateAvailable.value, ctx = navKey.currentContext;
  if (u == null || ctx == null || _dialogOpen) return;
  _dialogOpen = true;
  await showDialog<void>(context: ctx, barrierColor: const Color(0x66000000), builder: (_) => Stack(children: [Positioned.fill(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 9, sigmaY: 9), child: const SizedBox.expand())), _UpdateDialog(url: u.url, n: u.n)]));
  _dialogOpen = false;
}

/// Wraps the app: tiny badge when an update exists, and a gentle reminder each time the app is reopened.
class UpdateHost extends StatefulWidget {
  final Widget child;
  const UpdateHost({super.key, required this.child});
  @override
  State<UpdateHost> createState() => _UpdateHostState();
}

class _UpdateHostState extends State<UpdateHost> with WidgetsBindingObserver {
  DateTime? _away;
  bool _hidden = false; // "not interested" for this session
  Timer? _tm, _bt;
  bool _badge = false; // the glass notice shows for 5 s, then comes back a few minutes later

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.delayed(const Duration(seconds: 3), () async {
      await refreshUpdate();
      if (mounted && updateAvailable.value != null) showUpdatePrompt();
    });
    _tm = Timer.periodic(const Duration(minutes: 30), (_) => refreshUpdate());
    updateAvailable.addListener(_flash);
    _bt = Timer.periodic(const Duration(minutes: 5), (_) => _flash());
  }

  void _flash() {
    if (!mounted || updateAvailable.value == null || _hidden) return;
    setState(() => _badge = true);
    Future.delayed(const Duration(seconds: 5), () { if (mounted) setState(() => _badge = false); });
  }

  @override
  void dispose() {
    _bt?.cancel();
    updateAvailable.removeListener(_flash);
    _tm?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) async {
    if (s == AppLifecycleState.paused) {
      _away = DateTime.now();
    } else if (s == AppLifecycleState.resumed) {
      final long = _away != null && DateTime.now().difference(_away!).inMinutes >= 5;
      _away = null;
      await refreshUpdate();
      if (long && mounted && updateAvailable.value != null) {
        setState(() => _hidden = false);
        showUpdatePrompt();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      widget.child,
      ValueListenableBuilder<UpdateInfo?>(
        valueListenable: updateAvailable,
        builder: (_, u, __) {
          final pad = MediaQuery.of(context).padding.top, w = MediaQuery.of(context).size.width;
          final on = u != null && !_hidden && _badge;
          return Positioned.fill(
            child: Stack(children: [
              IslandCurtain(show: on, height: pad + 74),
              Positioned(
                top: pad + 8,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  ignoring: !on,
                  child: Center(
                    child: AnimatedSlide(
                      offset: on ? Offset.zero : const Offset(0, -2.6),
                      duration: const Duration(milliseconds: 520),
                      curve: on ? Curves.easeOutBack : Curves.easeIn,
                      child: AnimatedOpacity(
                        opacity: on ? 1 : 0,
                        duration: const Duration(milliseconds: 300),
                        child: GestureDetector(onTap: showUpdatePrompt, child: GlassCapsule(minWidth: w * .42, child: Text('نسخة جديدة', style: islandText(14, FontWeight.w800, Colors.white)))),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          );
        },
      ),
    ]);
  }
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
        if (!_go) TextButton(onPressed: () {
          updateAvailable.value = null;
          Navigator.of(context).pop();
        }, child: Text(t('upd_no'), style: const TextStyle(color: Th.muted))),
        if (!_go) TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('upd_later'), style: const TextStyle(color: Th.muted))),
        if (!_go) FilledButton(onPressed: _start, style: FilledButton.styleFrom(minimumSize: const Size(120, 44)), child: Text(t('upd_now'))),
      ],
    );
  }
}
