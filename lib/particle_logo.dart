import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The logo materialising from nothing: dust appears at random spots in the air, drifts together,
/// and the real mark fades in over it. Driven by an outside animation (0..1) so the intro can sequence the rest.
class ParticleLogo extends StatefulWidget {
  final Animation<double> t;
  final double size;
  const ParticleLogo({super.key, required this.t, this.size = 92});
  @override
  State<ParticleLogo> createState() => _ParticleLogoState();
}

class _ParticleLogoState extends State<ParticleLogo> {
  Float32List? _tg, _st, _meta; // meta: birth, delay, swirl
  int _n = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await rootBundle.load('assets/logo_white.png');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 130);
      final img = (await codec.getNextFrame()).image;
      final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bd == null || !mounted) return;
      final w = img.width, h = img.height, rnd = Random();
      final tg = <double>[], st = <double>[], me = <double>[];
      for (var y = 0; y < h; y += 2) {
        for (var x = 0; x < w; x += 2) {
          if (bd.getUint8((y * w + x) * 4 + 3) < 150) continue;
          tg..add((x + 1) / w)..add((y + 1) / h);
          // a random spot anywhere in a disc around the logo (not on a ring)
          final ang = rnd.nextDouble() * 2 * pi, rad = sqrt(rnd.nextDouble()) * 1.25;
          st..add(0.5 + cos(ang) * rad)..add(0.5 + sin(ang) * rad);
          me..add(rnd.nextDouble() * 0.4)..add(rnd.nextDouble() * 0.25)..add((rnd.nextDouble() - 0.5) * 0.35);
        }
      }
      setState(() {
        _n = tg.length ~/ 2;
        _tg = Float32List.fromList(tg);
        _st = Float32List.fromList(st);
        _meta = Float32List.fromList(me);
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s,
      child: AnimatedBuilder(
        animation: widget.t,
        builder: (context, _) {
          final t = widget.t.value;
          final solid = Curves.easeInOut.transform(((t - 0.8) / 0.2).clamp(0.0, 1.0));
          return Stack(fit: StackFit.expand, children: [
            if (_tg != null) CustomPaint(painter: _P(this, t, s, 1 - solid)),
            Opacity(opacity: _tg == null && t >= 1 ? 1 : solid, child: Image.asset('assets/logo_white.png', filterQuality: FilterQuality.high)),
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
    final tg = st._tg, sp = st._st, me = st._meta;
    if (tg == null || sp == null || me == null || fade <= 0) return;
    final soft = <Offset>[];
    final pts = Float32List(st._n * 2);
    var k = 0;
    for (var i = 0; i < st._n; i++) {
      final birth = me[i * 3], delay = me[i * 3 + 1], swirl = me[i * 3 + 2];
      final vis = ((t - birth) / 0.12).clamp(0.0, 1.0); // dust fades in at its own moment
      if (vis <= 0) continue;
      final m = Curves.easeInOutCubic.transform(((t - 0.32 - delay) / 0.45).clamp(0.0, 1.0));
      var x = sp[i * 2] + (tg[i * 2] - sp[i * 2]) * m;
      var y = sp[i * 2 + 1] + (tg[i * 2 + 1] - sp[i * 2 + 1]) * m;
      final sw = sin(pi * m) * swirl;
      x += -(y - 0.5) * sw;
      y += (x - 0.5) * sw;
      if (vis < 1) {
        soft.add(Offset(x * s, y * s));
      } else {
        pts[k++] = x * s;
        pts[k++] = y * s;
      }
    }
    final p = Paint()
      ..color = Color.fromRGBO(255, 255, 255, fade)
      ..isAntiAlias = true
      ..strokeWidth = s / 130 * 2.3
      ..strokeCap = StrokeCap.round;
    if (k > 0) canvas.drawRawPoints(ui.PointMode.points, Float32List.sublistView(pts, 0, k), p);
    if (soft.isNotEmpty) canvas.drawPoints(ui.PointMode.points, soft, Paint()..color = Color.fromRGBO(255, 255, 255, 0.4 * fade)..strokeWidth = s / 130 * 2.3..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _P old) => true;
}
