import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Night-sky effects behind the intro: stars that twinkle every ~10 s and a meteor crossing every ~17 s.
class Sky extends StatefulWidget {
  const Sky({super.key});
  @override
  State<Sky> createState() => _SkyState();
}

class _SkyState extends State<Sky> with SingleTickerProviderStateMixin {
  late final Ticker _tk;
  final ValueNotifier<double> _t = ValueNotifier<double>(0);
  late final List<_Star> _stars;

  @override
  void initState() {
    super.initState();
    final r = Random(5);
    _stars = List.generate(46, (_) => _Star(r.nextDouble(), r.nextDouble() * 0.62, 0.7 + r.nextDouble() * 1.1, 8 + r.nextDouble() * 6, r.nextDouble() * 14));
    _tk = createTicker((d) => _t.value = d.inMicroseconds / 1e6)..start();
  }

  @override
  void dispose() {
    _tk.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _SkyPainter(_stars, _t), size: Size.infinite)));
  }
}

class _Star {
  final double x, y, r, period, phase;
  _Star(this.x, this.y, this.r, this.period, this.phase);
}

class _SkyPainter extends CustomPainter {
  final List<_Star> stars;
  final ValueNotifier<double> t;
  _SkyPainter(this.stars, this.t) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final time = t.value;
    for (final s in stars) {
      final ph = ((time + s.phase) % s.period) / s.period; // 0..1
      final flare = max(0.0, 1 - (ph - 0.5).abs() / 0.07); // short bright flash once per period
      final a = 0.22 + 0.78 * flare * flare;
      final p = Paint()..color = Color.fromRGBO(255, 255, 255, a);
      final c = Offset(s.x * size.width, s.y * size.height);
      canvas.drawCircle(c, s.r * (1 + flare * 0.9), p);
      if (flare > 0.2) {
        final g = Paint()
          ..color = Color.fromRGBO(255, 255, 255, 0.35 * flare)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
        canvas.drawCircle(c, s.r * 3.2, g);
      }
    }
    // meteor: every 17 s, lasts 1.3 s, from the upper right toward the lower left
    const cycle = 17.0, dur = 1.3;
    final k = ((time - 4) / cycle).floor();
    if (time >= 4) {
      final lt = (time - 4) - k * cycle;
      if (lt < dur) {
        final rnd = Random(k * 7 + 3);
        final p = lt / dur;
        final start = Offset(size.width * (0.55 + rnd.nextDouble() * 0.45), size.height * (0.03 + rnd.nextDouble() * 0.2));
        final dir = Offset(-0.82, 0.57);
        final travel = size.width * 0.75;
        final head = start + dir * (travel * Curves.easeIn.transform(p));
        final tail = head - dir * (130 * sin(pi * p).clamp(0.05, 1.0));
        final alpha = sin(pi * p).clamp(0.0, 1.0);
        final paint = Paint()
          ..shader = LinearGradient(colors: [Color.fromRGBO(255, 255, 255, 0), Color.fromRGBO(255, 255, 255, 0.9 * alpha)]).createShader(Rect.fromPoints(tail, head))
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(tail, head, paint);
        canvas.drawCircle(head, 2.2, Paint()..color = Color.fromRGBO(255, 255, 255, alpha));
        canvas.drawCircle(head, 6, Paint()..color = Color.fromRGBO(255, 244, 214, 0.35 * alpha)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => false;
}
