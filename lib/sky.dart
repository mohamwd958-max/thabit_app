import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Night-sky effects behind the intro. Stars live only in the upper half (above the horizon) and
/// flash briefly at random times; a meteor crosses the high sky every 22-38 s in a random direction.
class Sky extends StatefulWidget {
  const Sky({super.key});
  @override
  State<Sky> createState() => _SkyState();
}

class _SkyState extends State<Sky> with SingleTickerProviderStateMixin {
  late final Ticker _tk;
  final ValueNotifier<double> _t = ValueNotifier<double>(0);
  late final List<_Star> _stars;
  late final List<_Meteor> _meteors;

  @override
  void initState() {
    super.initState();
    final r = Random();
    _stars = List.generate(34, (_) => _Star(r.nextDouble(), r.nextDouble() * 0.5, 0.45 + r.nextDouble() * 0.5, 6 + r.nextDouble() * 8, r.nextDouble() * 14));
    var at = 4 + r.nextDouble() * 4;
    _meteors = [];
    for (var i = 0; i < 400; i++) {
      final dirX = r.nextBool() ? 1.0 : -1.0;
      final dy = -0.15 + r.nextDouble() * 0.85; // some rise a little, most fall, always from the high sky
      final v = Offset(dirX, dy);
      _meteors.add(_Meteor(at, 2.4 + r.nextDouble() * 0.8, r.nextDouble(), 0.05 + r.nextDouble() * 0.2, v / v.distance));
      at += 22 + r.nextDouble() * 16;
    }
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
    return IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _SkyPainter(_stars, _meteors, _t), size: Size.infinite)));
  }
}

class _Star {
  final double x, y, r, period, phase;
  _Star(this.x, this.y, this.r, this.period, this.phase);
}

class _Meteor {
  final double at, dur, x, y;
  final Offset dir;
  _Meteor(this.at, this.dur, this.x, this.y, this.dir);
}

class _SkyPainter extends CustomPainter {
  final List<_Star> stars;
  final List<_Meteor> meteors;
  final ValueNotifier<double> t;
  _SkyPainter(this.stars, this.meteors, this.t) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final time = t.value;
    for (final s in stars) {
      final ph = ((time + s.phase) % s.period) / s.period;
      var f = max(0.0, 1 - (ph - 0.5).abs() / 0.045); // brief flash
      f = f * f * (3 - 2 * f);
      final a = 0.16 + 0.84 * f;
      final c = Offset(s.x * size.width, s.y * size.height);
      canvas.drawCircle(c, s.r * (1 + f * 0.7), Paint()..color = Color.fromRGBO(255, 255, 255, a));
      if (f > 0.15) {
        canvas.drawCircle(c, s.r * 2.6, Paint()..color = Color.fromRGBO(255, 255, 255, 0.28 * f)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      }
    }
    for (final m in meteors) {
      final lt = time - m.at;
      if (lt < 0) break;
      if (lt > m.dur) continue;
      final p = lt / m.dur;
      final start = Offset(size.width * (0.12 + m.x * 0.76), size.height * (0.03 + m.y * 0.28));
      final travel = size.width * 0.34;
      final head = start + m.dir * (travel * Curves.easeOut.transform(p) * 0.85 + travel * p * 0.15);
      final env = pow(sin(pi * p), 0.6).toDouble().clamp(0.0, 1.0);
      final tail = head - m.dir * (46 + 10 * env);
      final tailPaint = Paint()
        ..shader = LinearGradient(colors: [const Color(0x00FFFFFF), Color.fromRGBO(255, 255, 255, env)]).createShader(Rect.fromPoints(tail, head))
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(tail, head, tailPaint);
      canvas.drawCircle(head, 4.5, Paint()..color = Color.fromRGBO(255, 248, 230, 0.55 * env)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      canvas.drawCircle(head, 1.9, Paint()..color = Color.fromRGBO(255, 255, 255, env));
      break;
    }
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => false;
}
