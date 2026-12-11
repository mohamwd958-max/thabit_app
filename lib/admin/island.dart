import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'ui.dart';

class IslandMsg {
  final String title, body;
  final VoidCallback onTap;
  IslandMsg(this.title, this.body, this.onTap);
}

/// In-app notification "island": drops from the top, sits between the logo and the account buttons on a blurred capsule.
class InAppIsland extends StatefulWidget {
  final ValueNotifier<IslandMsg?> msg;
  const InAppIsland({super.key, required this.msg});
  @override
  State<InAppIsland> createState() => _InAppIslandState();
}

class _InAppIslandState extends State<InAppIsland> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520), reverseDuration: const Duration(milliseconds: 260));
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
    return Positioned(
      top: 8,
      left: 0,
      right: 0,
      child: Center(
        child: SlideTransition(
          position: Tween(begin: const Offset(0, -2.2), end: Offset.zero).animate(curve),
          child: FadeTransition(
            opacity: _c,
            child: GestureDetector(
              onTap: () { _t?.cancel(); _hide(); m.onTap(); },
              onVerticalDragEnd: (d) { if ((d.primaryVelocity ?? 0) < 0) { _t?.cancel(); _hide(); } },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    constraints: BoxConstraints(maxWidth: w - 190, minWidth: 130),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(color: const Color(0xCC17171A), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0x2EFFFFFF)), boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 22, offset: Offset(0, 6))]),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 8, height: 8, decoration: const BoxDecoration(color: kAc, shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 12, decoration: TextDecoration.none)),
                          Text(m.body, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk2, fontSize: 11, fontWeight: FontWeight.w500, decoration: TextDecoration.none)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
