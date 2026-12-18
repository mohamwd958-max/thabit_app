import 'dart:ui';
import 'package:flutter/material.dart';
import '../strings.dart';
import '../theme.dart';
import 'account_page.dart';

class _Item {
  final String key;
  final IconData icon;
  const _Item(this.key, this.icon);
}

const _train = [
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
  Icons.storefront_outlined,
  Icons.notifications_none,
  Icons.send_outlined,
  Icons.calendar_today_outlined,
  Icons.headset_mic_outlined,
  Icons.star_outline,
  Icons.account_balance_wallet_outlined,
];

/// Screen 2: Home, rebuilt from the website: black page, header, greeting, pill search bar, and the side drawer.
class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> profile;
  final Future<void> Function() onLogout;
  const HomeScreen({super.key, required this.profile, required this.onLogout});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _open = false;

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
        Container(
          width: 14,
          height: 14,
          decoration: const BoxDecoration(color: Color(0xFF22C55E), shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x8022C55E), blurRadius: 10)]),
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
        ]),
      ),
    );
  }

  Widget _row(_Item i) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _soon,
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
              for (final ic in _quick) _circle(Icon(ic, size: 18, color: Th.cream), onTap: _soon, size: 44),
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
