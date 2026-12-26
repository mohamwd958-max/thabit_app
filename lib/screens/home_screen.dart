import 'dart:ui';
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import '../notify.dart';
import 'student_api.dart';
import 'student_messenger.dart';
import 'student_web.dart';
import '../strings.dart';
import '../theme.dart';
import 'account_page.dart';

class _Item {
  final String key;
  final IconData icon;
  const _Item(this.key, this.icon);
}

const _train = [
  _Item('messenger', Icons.chat_bubble_outline),
  _Item('compass', Icons.explore_outlined),
  _Item('dash', Icons.dashboard_outlined),
  _Item('ydict', Icons.auto_stories_outlined),
  _Item('res', Icons.folder_open_outlined),
  _Item('dict', Icons.smartphone_outlined),
  _Item('mirror', Icons.psychology_alt_outlined),
  _Item('space', Icons.edit_note),
  _Item('library', Icons.video_library_outlined),
  _Item('passist', Icons.mic_none),
];
const _gen = [_Item('translate', Icons.translate)];
const _quick = [
  (Icons.storefront_outlined, 'store'),
  (Icons.notifications_none, 'feed'),
  (Icons.send_outlined, 'messenger'),
  (Icons.calendar_today_outlined, 'calendar'),
  (Icons.headset_mic_outlined, 'support'),
  (Icons.star_outline, 'view'),
  (Icons.account_balance_wallet_outlined, 'finance'),
];

/// Screen 2: Home, rebuilt from the website: black page, header, greeting, pill search bar, and the side drawer.
class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> profile;
  final String token;
  final Future<void> Function() onLogout;
  const HomeScreen({super.key, required this.profile, required this.token, required this.onLogout});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _open = false;
  Map<String, dynamic>? _last;
  int _unread = 0;

  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _loadHome();
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => _check());
    Future.delayed(const Duration(seconds: 3), _check);
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  /// New trainer message / new update -> a phone notification (first run only records where we are, it never replays old ones).
  Future<void> _check() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final bg = WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed;
      final n = await trpc('trainee_notifications', widget.token);
      if (n is List) {
        final vis = n.whereType<Map>().where((e) => e['read_at'] == null && e['expired'] != true && e['kind'] != 'badge' && '${e['title'] ?? ''}'.isNotEmpty).toList();
        final top = vis.fold<int>(0, (a, e) => (e['id'] as num).toInt() > a ? (e['id'] as num).toInt() : a);
        final last = sp.getInt('n_last_notif');
        if (mounted) setState(() => _unread = vis.length);
        if (last == null) {
          await sp.setInt('n_last_notif', top);
        } else if (top > last) {
          final f = vis.where((e) => (e['id'] as num).toInt() > last).toList();
          await sp.setInt('n_last_notif', top);
          if (bg && f.isNotEmpty) Notify.msg('${f.first['title']}', '${f.first['body'] ?? ''}', id: 104, channel: 'thabit_feed', channelName: 'Updates');
        }
      }
      final m = await trpc('trainee_msg_list', widget.token, {'p_after': 0});
      if (m is Map && m['ok'] == true && m['messages'] is List) {
        final tr = (m['messages'] as List).whereType<Map>().where((e) => e['sender'] == 'trainer').toList();
        final top = tr.fold<int>(0, (a, e) => (e['id'] as num).toInt() > a ? (e['id'] as num).toInt() : a);
        final last = sp.getInt('n_last_msg');
        if (last == null) {
          await sp.setInt('n_last_msg', top);
        } else if (top > last) {
          await sp.setInt('n_last_msg', top);
          final f = tr.where((e) => (e['id'] as num).toInt() == top).first;
          final k = '${f['kind'] ?? 'text'}';
          if (bg) Notify.msg('المدرّب', k == 'audio' ? '🎤 رسالة صوتية' : k == 'image' ? '🖼 صورة' : '${f['body'] ?? ''}');
        }
      }
    } catch (_) {}
  }

  Future<void> _loadHome() async {
    try {
      final r = await trpc('trainee_route', widget.token);
      if (r is Map && r['sessions'] is List && (r['sessions'] as List).isNotEmpty && mounted) {
        setState(() => _last = Map<String, dynamic>.from((r['sessions'] as List).first as Map));
      }
    } catch (_) {}
    try {
      final n = await trpc('trainee_notifications', widget.token);
      if (n is List && mounted) setState(() => _unread = n.where((e) => e is Map && e['read_at'] == null && e['expired'] != true && e['kind'] != 'badge').length);
    } catch (_) {}
  }

  void _openFeature(String k) {
    setState(() => _open = false);
    if (k == 'messenger') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentMessenger(token: widget.token, openWeb: _web)));
      return;
    }
    _web(k);
  }

  void _web(String k) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentWeb(token: widget.token, profile: widget.profile, feature: k, onLogout: () async {
      Navigator.of(context).popUntil((r) => r.isFirst);
      await widget.onLogout();
    }))).then((_) => _loadHome());
  }

  String get _name {
    for (final k in ['name', 'trainee', 'full_name', 'username']) {
      final v = widget.profile[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return '';
  }

  String get _first => _name.split(RegExp(r'\s+')).first;

  void _soon() => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('soon'))));

  Widget _circle(Widget child, {VoidCallback? onTap, double size = 36}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Th.pill, shape: BoxShape.circle, border: Border.all(color: const Color(0x24FFFFFF))),
        child: child,
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(textDirection: TextDirection.ltr, children: [
        Image.asset('assets/logo_white.png', width: 28, height: 28),
        const Spacer(),
        GestureDetector(
          onTap: () => _openFeature('feed'),
          child: Container(
            constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
            padding: _unread > 0 ? const EdgeInsets.symmetric(horizontal: 5) : EdgeInsets.zero,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: _unread > 0 ? const Color(0xFFEF4444) : const Color(0xFF22C55E), borderRadius: BorderRadius.circular(9), boxShadow: const [BoxShadow(color: Color(0x8022C55E), blurRadius: 10)]),
            child: _unread > 0 ? Text('$_unread', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)) : null,
          ),
        ),
        const SizedBox(width: 18),
        // Tapping the avatar opens the account screen (language, attendance type…);
        // it no longer logs the trainee out by itself — logging out is a separate,
        // confirmed action inside that screen.
        _circle(
          Text(_first.isEmpty ? '؟' : _first.characters.first, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Th.cream)),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AccountPage(profile: widget.profile, onLogout: widget.onLogout))),
          size: 38,
        ),
      ]),
    );
  }

  Widget _center() {
    final h = DateTime.now().hour;
    final g = t(h < 12 ? 'greet_m' : 'greet_e');
    return Align(
      alignment: const Alignment(0, 0.38),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_first.isEmpty ? g : (isAr ? '$g يا $_first' : '$g, $_first'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: Th.cream)),
          const SizedBox(height: 6),
          Text(t('how'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Color(0xB3ECE8DF))),
          const SizedBox(height: 20),
          Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(color: Th.pill, borderRadius: BorderRadius.circular(30), border: Border.all(color: const Color(0x1AFFFFFF))),
            child: Row(children: [
              IconButton(onPressed: _soon, icon: const Icon(Icons.add, color: Th.cream)),
              Expanded(child: Text(t('ph'), style: const TextStyle(fontSize: 15.5, color: Color(0xB8ECE8DF)))),
              IconButton(onPressed: _soon, icon: const Icon(Icons.mic_none, color: Th.cream)),
            ]),
          ),
          if (_last != null) ...[
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () => _openFeature('compass'),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Th.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x1AFFFFFF))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('آخر جلسة · #${_last!['no'] ?? ''} · ${_last!['day'] ?? ''}', style: const TextStyle(fontSize: 12, color: Th.muted)),
                  const SizedBox(height: 4),
                  Text('${_last!['title'] ?? _last!['sub'] ?? ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Th.cream)),
                  if ('${_last!['route'] ?? ''}'.isNotEmpty && _last!['route'] != null) ...[const SizedBox(height: 4), Text('${_last!['route']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Color(0xB3ECE8DF)))],
                ]),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _row(_Item i) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _openFeature(i.key),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Row(children: [
          Icon(i.icon, size: 24, color: Th.cream),
          const SizedBox(width: 16),
          Expanded(child: Text(t('i_${i.key}'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Th.cream), overflow: TextOverflow.ellipsis)),
        ]),
      ),
    );
  }

  Widget _drawer(double w) {
    return Positioned(
      top: 118,
      bottom: 24,
      // Always on the left, regardless of app language (the trainee asked for this
      // explicitly — it used to flip to the right side in Arabic).
      left: 14,
      right: null,
      width: w * 0.66 > 300 ? 300 : w * 0.66,
      child: Container(
        decoration: BoxDecoration(color: const Color(0xF5121214), borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0x1AFFFFFF))),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 16), children: [
            GestureDetector(
              onTap: () => setState(() => _open = false),
              child: Container(
                height: 42,
                decoration: BoxDecoration(color: Th.pill, borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0x1AFFFFFF))),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.home_outlined, size: 20, color: Th.cream),
                  const SizedBox(width: 10),
                  Text(t('home'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Th.cream)),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final q in _quick) _circle(Icon(q.$1, size: 18, color: Th.cream), onTap: () => _openFeature(q.$2), size: 44),
            ]),
            const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(height: 1, color: Color(0x1AFFFFFF))),
            Text(t('grp'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Th.cream)),
            const SizedBox(height: 2),
            Text(t('sec_train'), style: const TextStyle(fontSize: 14, color: Th.muted)),
            const SizedBox(height: 6),
            for (final i in _train) _row(i),
            const SizedBox(height: 6),
            Text(t('sec_gen'), style: const TextStyle(fontSize: 14, color: Th.muted)),
            const SizedBox(height: 6),
            for (final i in _gen) _row(i),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (context, _, __) => Scaffold(
        backgroundColor: Colors.black,
        body: LayoutBuilder(builder: (context, c) {
          return Stack(children: [
            SafeArea(
              child: Stack(children: [
                _header(),
                _center(),
              ]),
            ),
            if (_open)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => setState(() => _open = false),
                  child: ClipRect(
                    child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7), child: Container(color: const Color(0x66000000))),
                  ),
                ),
              ),
            SafeArea(
              child: Stack(children: [
                Positioned(
                  top: 62,
                  left: 16,
                  right: null,
                  child: _circle(Icon(_open ? Icons.close : Icons.menu, size: 20, color: Th.cream), onTap: () => setState(() => _open = !_open)),
                ),
                if (_open) _drawer(c.maxWidth),
              ]),
            ),
          ]);
        }),
      ),
    );
  }
}
