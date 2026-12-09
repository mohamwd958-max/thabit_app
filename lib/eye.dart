import 'package:flutter/material.dart';

/// A plain password eye. Nothing opens or closes: when the password is shown the pupil glows soft yellow.
/// Without any password typed it is dimmed and does nothing.
class EyeButton extends StatelessWidget {
  final bool shown, enabled;
  final VoidCallback onTap;
  const EyeButton({super.key, required this.shown, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: SizedBox(
        width: 52,
        height: 52,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: enabled ? 1 : 0.32,
          child: CustomPaint(painter: _EyePainter(shown && enabled)),
        ),
      ),
    );
  }
}

class _EyePainter extends CustomPainter {
  final bool glow;
  _EyePainter(this.glow);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, cy = h / 2;
    const cream = Color(0xFFECE8DF);
    final x0 = w * 0.18, x1 = w * 0.82;
    final path = Path()
      ..moveTo(x0, cy)
      ..quadraticBezierTo(w / 2, cy - h * 0.40, x1, cy)
      ..quadraticBezierTo(w / 2, cy + h * 0.40, x0, cy);
    canvas.drawPath(path, Paint()..color = cream..style = PaintingStyle.stroke..strokeWidth = 1.8..strokeJoin = StrokeJoin.round);
    final c = Offset(w / 2, cy);
    if (glow) {
      canvas.drawCircle(c, h * 0.2, Paint()..color = const Color.fromRGBO(255, 214, 80, 0.75)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
      canvas.drawCircle(c, h * 0.105, Paint()..color = const Color(0xFFFFE27A));
    } else {
      canvas.drawCircle(c, h * 0.105, Paint()..color = cream);
    }
  }

  @override
  bool shouldRepaint(covariant _EyePainter old) => old.glow != glow;
}
