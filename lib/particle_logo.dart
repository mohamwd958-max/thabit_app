import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The logo assembling itself from scattered white pixels (the website's intro effect).
class ParticleLogo extends StatefulWidget {
  final double size;
  const ParticleLogo({super.key, this.size = 100});
  @override
  State<ParticleLogo> createState() => _ParticleLogoState();
}

class _ParticleLogoState extends State<ParticleLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));
  Float32List? _target, _start;
  Float32List? _delay;
  int _n = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await rootBundle.load('assets/logo_white.png');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 150);
      final fr = await codec.getNextFrame();
      final img = fr.image;
      final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bd == null || !mounted) return;
      final w = img.width, h = img.height;
      final rnd = Random(11);
      final tg = <double>[], st = <double>[], dl = <double>[];
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          if (bd.getUint8((y * w + x) * 4 + 3) < 150) continue;
          tg..add((x + 0.5) / w)..add(y / h);
          final ang = rnd.nextDouble() * 2 * pi, dist = 0.7 + rnd.nextDouble() * 2.2;
          st..add(0.5 + cos(ang) * dist)..add(0.5 + sin(ang) * dist);
          dl.add(rnd.nextDouble() * 0.45);
        }
      }
      setState(() {
        _n = dl.length;
        _target = Float32List.fromList(tg);
        _start = Float32List.fromList(st);
        _delay = Float32List.fromList(dl);
      });
      _c.forward();
    } catch (_) {
      // If decoding fails, just show the plain logo.
      if (mounted) _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final solid = Curves.easeInOut.transform(((_c.value - 0.80) / 0.20).clamp(0.0, 1.0));
          return Stack(fit: StackFit.expand, children: [
            if (_target == null) const SizedBox.shrink() else CustomPaint(painter: _P(this, _c.value, s, 1 - solid)),
            Opacity(opacity: _target == null && _c.value >= 1 ? 1 : solid, child: Image.asset('assets/logo_white.png', filterQuality: FilterQuality.high)),
          ]);
        },
      ),
    );
  }
}

class _P extends CustomPainter {
  final _ParticleLogoState st;
  final double t, s, fade;
  _P(this.st, this.t, this.s, this.fade);

  @override
  void paint(Canvas canvas, Size size) {
    final tg = st._target, sp = st._start, dl = st._delay;
    if (tg == null || sp == null || dl == null) return;
    final pts = Float32List(st._n * 2);
    for (var i = 0; i < st._n; i++) {
      final local = ((t - dl[i]) / (1 - dl[i])).clamp(0.0, 1.0);
      final e = Curves.easeOutCubic.transform(local);
      pts[i * 2] = (sp[i * 2] + (tg[i * 2] - sp[i * 2]) * e) * s;
      pts[i * 2 + 1] = (sp[i * 2 + 1] + (tg[i * 2 + 1] - sp[i * 2 + 1]) * e) * s;
    }
    final p = Paint()
      ..color = Color.fromRGBO(255, 255, 255, fade)
      ..isAntiAlias = true
      ..strokeWidth = s / 150 * 1.55
      ..strokeCap = StrokeCap.round;
    canvas.drawRawPoints(ui.PointMode.points, pts, p);
  }

  @override
  bool shouldRepaint(covariant _P old) => old.t != t || old.fade != fade;
}
