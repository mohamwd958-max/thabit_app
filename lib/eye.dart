import 'dart:math';
import 'package:flutter/material.dart';

/// Password eye: closed by default; tapping opens it and the pupil glows a soft yellow.
class EyeButton extends StatefulWidget {
  final bool open;
  final VoidCallback onTap;
  const EyeButton({super.key, required this.open, required this.onTap});
  @override
  State<EyeButton> createState() => _EyeButtonState();
}

class _EyeButtonState extends State<EyeButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380), value: widget.open ? 1 : 0);

  @override
  void didUpdateWidget(covariant EyeButton old) {
    super.didUpdateWidget(old);
    if (old.open != widget.open) widget.open ? _c.forward() : _c.reverse();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: SizedBox(
        width: 52,
        height: 52,
        child: AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(painter: _EyePainter(Curves.easeOutCubic.transform(_c.value)))),
      ),
    );
  }
}

class _EyePainter extends CustomPainter {
  final double o; // 0 closed .. 1 open
  _EyePainter(this.o);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, cy = h / 2;
    const cream = Color(0xFFECE8DF);
    final x0 = w * 0.2, x1 = w * 0.8;
    final upC = cy - o * h * 0.34 + (1 - o) * h * 0.10;
    final loC = cy + o * h * 0.34 + (1 - o) * h * 0.10;
    final line = Paint()
      ..color = cream
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(x0, cy)
      ..quadraticBezierTo(w / 2, upC * 2 - cy, x1, cy)
      ..quadraticBezierTo(w / 2, loC * 2 - cy, x0, cy);
    canvas.drawPath(path, line);
    if (o < 0.6) {
      final la = (1 - o / 0.6).clamp(0.0, 1.0);
      final lp = Paint()
        ..color = cream.withAlpha((255 * la).round())
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      for (final f in [0.34, 0.5, 0.66]) {
        final x = x0 + (x1 - x0) * f;
        final ang = (f - 0.5) * 1.0;
        final y = cy + h * 0.10 * 0.5 + (1 - (2 * (f - 0.5)).abs() * (2 * (f - 0.5)).abs()) * h * 0.06;
        canvas.drawLine(Offset(x, y + h * 0.015), Offset(x + sin(ang) * 3, y + h * 0.1), lp);
      }
    }
    if (o > 0.25) {
      final a = ((o - 0.25) / 0.75).clamp(0.0, 1.0);
      final c = Offset(w / 2, cy);
      final glow = Paint()
        ..color = Color.fromRGBO(255, 214, 80, 0.7 * a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
      canvas.drawCircle(c, h * 0.16, glow);
      canvas.drawCircle(c, h * 0.255 * a, Paint()..color = cream.withAlpha((200 * a).round())..style = PaintingStyle.stroke..strokeWidth = 1.5);
      canvas.drawCircle(c, h * 0.105, Paint()..color = Color.fromRGBO(255, 226, 120, a));
    }
  }

  @override
  bool shouldRepaint(covariant _EyePainter old) => old.o != o;
}
