import 'package:flutter/material.dart';

/// A small plain password eye. Nothing opens or closes: when the password is shown the pupil glows soft yellow.
/// With nothing typed it is dimmed and does nothing.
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
        width: 50,
        height: 52,
        child: Center(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: enabled ? 1 : 0.3,
            child: SizedBox(width: 24, height: 16, child: CustomPaint(painter: _EyePainter(shown && enabled))),
          ),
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
    final path = Path()
      ..moveTo(0, cy)
      ..quadraticBezierTo(w / 2, cy - h * 0.95, w, cy)
      ..quadraticBezierTo(w / 2, cy + h * 0.95, 0, cy);
    canvas.drawPath(path, Paint()..color = cream..style = PaintingStyle.stroke..strokeWidth = 1.4..strokeJoin = StrokeJoin.round);
    final c = Offset(w / 2, cy);
    if (glow) {
      canvas.drawCircle(c, h * 0.42, Paint()..color = const Color.fromRGBO(255, 214, 80, 0.75)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      canvas.drawCircle(c, h * 0.2, Paint()..color = const Color(0xFFFFE27A));
    } else {
      canvas.drawCircle(c, h * 0.2, Paint()..color = cream);
    }
  }

  @override
  bool shouldRepaint(covariant _EyePainter old) => old.glow != glow;
}
