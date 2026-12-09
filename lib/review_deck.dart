import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'strings.dart';
import 'theme.dart';

const double _ratio = 0.707; // card width / height (the site's card back is 400x566)

Future<List<Map<String, dynamic>>> _loadReviews() async {
  try {
    final j = jsonDecode(await rootBundle.loadString('assets/reviews.json')) as List;
    return j.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  } catch (_) {
    return [];
  }
}

String _tr(dynamic m) => m is Map ? '${m[lang.value] ?? m['ar'] ?? ''}' : '';

/// A card back that slides up from below the screen (like inserting a card) and rests with a small
/// attention-getting sliver showing under the login box. Tapping it opens the deck.
class ReviewSliver extends StatefulWidget {
  final VoidCallback onTap;
  final bool hidden;
  const ReviewSliver({super.key, required this.onTap, this.hidden = false});
  @override
  State<ReviewSliver> createState() => _ReviewSliverState();
}

class _ReviewSliverState extends State<ReviewSliver> with TickerProviderStateMixin {
  late final AnimationController _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1300), () {
      if (mounted) _rise.forward();
    });
  }

  @override
  void dispose() {
    _rise.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const w = 250.0, h = w / _ratio, show = 40.0;
    return AnimatedBuilder(
      animation: Listenable.merge([_rise, _pulse]),
      builder: (context, _) {
        final r = Curves.easeOutCubic.transform(_rise.value);
        final bob = sin(_pulse.value * pi) * 4 * _rise.value;
        final dy = h - (show * r) + bob - (r < 1 ? 0 : 0);
        return Center(child: Opacity(
          opacity: widget.hidden ? 0 : 1,
          child: Transform.translate(
            offset: Offset(0, dy),
            child: GestureDetector(
              onTap: widget.hidden ? null : widget.onTap,
              child: Container(
                width: w,
                height: h,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Color.fromRGBO(255, 244, 214, 0.16 + 0.26 * _pulse.value), blurRadius: 18 + 10 * _pulse.value)],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(fit: StackFit.expand, children: [
                    Image.asset('assets/card_back.webp', fit: BoxFit.cover),
                    Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 9),
                        child: Text('✦  ${t('reviews')}  ✦', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(blurRadius: 6, color: Colors.black)])),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ));
      },
    );
  }
}

/// Full-screen deck: the cards gather, fan out in a circle, then flip one by one. Tap a card to read it.
Future<void> showReviewDeck(BuildContext context) {
  return Navigator.of(context).push(PageRouteBuilder(
    opaque: false,
    barrierColor: Colors.black87,
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, __, ___) => const _Deck(),
    transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
  ));
}

class _Deck extends StatefulWidget {
  const _Deck();
  @override
  State<_Deck> createState() => _DeckState();
}

class _DeckState extends State<_Deck> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200))..forward();
  late final AnimationController _z = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  List<Map<String, dynamic>> _r = [];
  int _sel = -1;

  @override
  void initState() {
    super.initState();
    _loadReviews().then((v) {
      if (mounted) setState(() => _r = v);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    _z.dispose();
    super.dispose();
  }

  double _seg(double v, double a, double b) => ((v - a) / (b - a)).clamp(0.0, 1.0);

  Future<void> _tap(int i) async {
    if (_c.value < 0.95) return;
    if (_sel == i) {
      await _z.reverse();
      if (mounted) setState(() => _sel = -1);
    } else if (_sel == -1) {
      setState(() => _sel = i);
      _z.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = _r.length;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(builder: (context, bc) {
        final W = bc.maxWidth, H = bc.maxHeight;
        final cx = W / 2, cy = H / 2;
        final cw = min(132.0, W * 0.36), ch = cw / _ratio;
        final R = min(W, H) * 0.29;
        final zw = min(W - 36, 320.0), zh = min(zw / _ratio, H - 120);
        return Stack(children: [
          Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _sel >= 0 ? _tap(_sel) : null)),
          AnimatedBuilder(
            animation: Listenable.merge([_c, _z]),
            builder: (context, _) {
              final v = _c.value;
              final g = Curves.easeOutCubic.transform(_seg(v, 0.0, 0.2));
              final f = Curves.easeInOutCubic.transform(_seg(v, 0.24, 0.46));
              final z = Curves.easeInOutCubic.transform(_z.value);
              final order = [for (var i = 0; i < n; i++) i];
              if (_sel >= 0) {
                order.remove(_sel);
                order.add(_sel);
              }
              return Stack(clipBehavior: Clip.none, children: [
                for (final i in order) _card(i, n, W, H, cx, cy, cw, ch, R, zw, zh, v, g, f, z),
              ]);
            },
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(t('reviews'), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 17)),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: IconButton(onPressed: () => Navigator.of(context).pop(), tooltip: t('close'), icon: const Icon(Icons.close, color: Th.cream)),
            ),
          ),
        ]);
      }),
    );
  }

  Widget _card(int i, int n, double W, double H, double cx, double cy, double cw, double ch, double R, double zw, double zh, double v, double g, double f, double z) {
    final ang = -pi / 2 + i * 2 * pi / n;
    // start: the sliver position (low, centre), then a tight stack, then the circle
    final sx = cx, sy = H + ch * 0.3;
    final stackX = cx + (i - (n - 1) / 2) * 2.0, stackY = cy + (i - (n - 1) / 2) * 1.5;
    var x = sx + (stackX - sx) * g, y = sy + (stackY - sy) * g;
    var rot = (i - (n - 1) / 2) * 0.03 * g;
    x += (cx + cos(ang) * R - stackX) * f;
    y += (cy + sin(ang) * R - stackY) * f;
    rot += ((ang + pi / 2) * 0.32 - (i - (n - 1) / 2) * 0.03 * g) * f;
    var w = cw, h = ch;
    final sel = i == _sel;
    if (sel) {
      x += (cx - x) * z;
      y += (cy - y) * z;
      rot *= (1 - z);
      w = cw + (zw - cw) * z;
      h = ch + (zh - ch) * z;
    }
    final fl = Curves.easeInOutCubic.transform(_seg(v, 0.52 + i * 0.09, 0.66 + i * 0.09));
    final angle = pi * fl;
    final face = angle > pi / 2;
    final rev = _r[i];
    final dim = _sel >= 0 && !sel ? 0.35 : 1.0;
    return Positioned(
      left: x - w / 2,
      top: y - h / 2,
      width: w,
      height: h,
      child: Opacity(
        opacity: dim,
        child: GestureDetector(
          onTap: () => _tap(i),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0013)
              ..rotateZ(rot)
              ..rotateY(angle),
            child: face
                ? Transform(alignment: Alignment.center, transform: Matrix4.identity()..rotateY(pi), child: _face(rev, w, h, sel && z > 0.6))
                : ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: DecoratedBox(
                      decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 10)]),
                      child: Image.asset('assets/card_back.webp', fit: BoxFit.cover, width: w, height: h),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _face(Map<String, dynamic> r, double w, double h, bool full) {
    return Container(
      padding: EdgeInsets.all(full ? 18 : 9),
      decoration: BoxDecoration(
        color: const Color(0xFF111113),
        borderRadius: BorderRadius.circular(full ? 20 : 12),
        border: Border.all(color: const Color(0x33ECE8DF)),
        boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 12)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_tr(r['n']), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: full ? 18 : 11.5)),
        const SizedBox(height: 2),
        Text(_tr(r['r']), maxLines: full ? 3 : 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Th.muted, fontSize: full ? 12 : 8.5, fontWeight: FontWeight.w600)),
        Divider(color: const Color(0x22FFFFFF), height: full ? 22 : 10),
        Expanded(
          child: full
              ? SingleChildScrollView(child: Text(_tr(r['q']), style: const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.6)))
              : Text(_tr(r['q']), overflow: TextOverflow.fade, style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 9.5, height: 1.45)),
        ),
      ]),
    );
  }
}
