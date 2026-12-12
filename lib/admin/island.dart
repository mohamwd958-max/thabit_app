import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class IslandMsg {
  final String title, body;
  final VoidCallback onTap;
  IslandMsg(this.title, this.body, this.onTap);
}

TextStyle islandText(double size, FontWeight w, Color c) => GoogleFonts.cairo(fontSize: size, fontWeight: w, color: c, decoration: TextDecoration.none);

/// Black curtain that hides the logo / language row while a notification is shown.
class IslandCurtain extends StatelessWidget {
  final bool show;
  final double height;
  const IslandCurtain({super.key, required this.show, required this.height});
  @override
  Widget build(BuildContext context) => Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: height,
        child: IgnorePointer(
          child: AnimatedOpacity(
            opacity: show ? 1 : 0,
            duration: const Duration(milliseconds: 380),
            child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF000000), Color(0xF2000000), Color(0x00000000)], stops: [0, .72, 1]))),
          ),
        ),
      ),
    );
}

/// Frosted glass capsule: a soft green light drifts randomly behind it, no border, no dots.
class GlassCapsule extends StatefulWidget {
  final Widget child;
  final double minWidth;
  const GlassCapsule({super.key, required this.child, this.minWidth = 120});
  @override
  State<GlassCapsule> createState() => _GlassCapsuleState();
}

class _GlassCapsuleState extends State<GlassCapsule> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: Duration(milliseconds: 2600 + math.Random().nextInt(1200)))..repeat();
  final double _y = math.Random().nextDouble() * 1.2 - .6, _ph = math.Random().nextDouble();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minWidth: widget.minWidth),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 26, offset: Offset(0, 8))]),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _a,
              builder: (_, __) {
                final t = (_a.value + _ph) % 1.0;
                return Align(alignment: Alignment(-1.5 + 3 * t, _y), child: Container(width: 110, height: 110, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0xCC34D399), Color(0x0034D399)]))));
              },
            ),
          ),
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0x55FFFFFF), Color(0x1AFFFFFF), Color(0x33FFFFFF)], stops: [0, .55, 1]))),
            ),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8), child: widget.child),
        ]),
      ),
    );
  }
}

/// In-app notification: slides from the top over the logo (which a black curtain hides) and leaves after 5 s.
class InAppIsland extends StatefulWidget {
  final ValueNotifier<IslandMsg?> msg;
  const InAppIsland({super.key, required this.msg});
  @override
  State<InAppIsland> createState() => _InAppIslandState();
}

class _InAppIslandState extends State<InAppIsland> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 560), reverseDuration: const Duration(milliseconds: 280));
  IslandMsg? _cur;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    widget.msg.addListener(_on);
  }

  void _on() {
    final m = widget.msg.value;
    if (m == null) return;
    _t?.cancel();
    setState(() => _cur = m);
    _c.forward(from: 0);
    _t = Timer(const Duration(seconds: 5), _hide);
  }

  Future<void> _hide() async {
    await _c.reverse();
    if (mounted) setState(() => _cur = null);
    widget.msg.value = null;
  }

  @override
  void dispose() {
    _t?.cancel();
    widget.msg.removeListener(_on);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = _cur;
    if (m == null) return const SizedBox.shrink();
    final w = MediaQuery.of(context).size.width;
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
    return Positioned.fill(
      child: Stack(children: [
        AnimatedBuilder(animation: _c, builder: (_, __) => IslandCurtain(show: _c.value > .05 && _c.status != AnimationStatus.reverse, height: 70)),
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: Center(
            child: SlideTransition(
              position: Tween(begin: const Offset(0, -2.4), end: Offset.zero).animate(curve),
              child: FadeTransition(
                opacity: _c,
                child: GestureDetector(
                  onTap: () { _t?.cancel(); _hide(); m.onTap(); },
                  onVerticalDragEnd: (d) { if ((d.primaryVelocity ?? 0) < 0) { _t?.cancel(); _hide(); } },
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: w - 40),
                    child: GlassCapsule(
                      minWidth: w * .5,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: islandText(13, FontWeight.w800, Colors.white)),
                        Text(m.body, maxLines: 1, overflow: TextOverflow.ellipsis, style: islandText(11.5, FontWeight.w600, const Color(0xCCFFFFFF))),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
