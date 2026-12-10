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
    const w = 190.0, h = w / _ratio, show = 36.0;
    return AnimatedBuilder(
      animation: Listenable.merge([_rise, _pulse]),
      builder: (context, _) {
        final r = Curves.easeOutCubic.transform(_rise.value);
        final bob = -Curves.easeInOut.transform(_pulse.value) * 16 * _rise.value;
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
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                          decoration: BoxDecoration(color: const Color(0xB3000000), borderRadius: BorderRadius.circular(10)),
                          child: Text(t('reviews'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Th.cream)),
                        ),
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
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..forward();
  late final AnimationController _z = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  List<Map<String, dynamic>> _r = [];
  int _sel = -1, _top = -1;
  final Map<int, Offset> _off = {};
  final Set<int> _gone = {}, _read = {};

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

  Future<void> _select(int i) async {
    if (_sel != -1 || _c.value < 0.9) return;
    setState(() {
      _sel = i;
      _top = i;
      _read.add(i);
    });
    await _z.forward(from: 0);
  }

  Future<void> _bgTap() async {
    if (_sel >= 0) {
      await _z.reverse();
      if (mounted) setState(() => _sel = -1);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = _r.length;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(builder: (context, bc) {
        final W = bc.maxWidth, H = bc.maxHeight;
        return Stack(children: [
          Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _bgTap)),
          AnimatedBuilder(
            animation: Listenable.merge([_c, _z]),
            builder: (context, _) {
              final order = [for (var i = 0; i < n; i++) if (!_gone.contains(i)) i];
              order.sort((a, b) => (a == _top ? 1 : 0).compareTo(b == _top ? 1 : 0));
              return Stack(clipBehavior: Clip.none, children: [for (final i in order) _card(i, n, W, H)]);
            },
          ),
          IgnorePointer(
            child: SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 52),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(t('reviews'), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 18)),
                    const SizedBox(height: 4),
                    Opacity(opacity: _sel >= 0 ? 0 : 0.7, child: Text(t('pick_card'), style: const TextStyle(color: Th.muted, fontSize: 13.5, fontWeight: FontWeight.w600))),
                  ]),
                ),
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

  Widget _card(int i, int n, double W, double H) {
    final v = _c.value;
    final g = Curves.easeOutCubic.transform(_seg(v, 0.0, 0.35));
    final f = Curves.easeInOutCubic.transform(_seg(v, 0.3, 1.0));
    final cx = W / 2, cy = H * 0.5;
    final cw = min(112.0, W * 0.3), ch = cw / _ratio;
    final gap = min(46.0, (H * 0.5) / max(1, n - 1));
    final ax = cx, ay = cy + (i - (n - 1) / 2) * gap;
    final sx = cx, sy = H + ch;
    final off = _off[i] ?? Offset.zero;
    var x = sx + (ax - sx) * f, y = sy + (ay - sy) * f;
    var rot = 0.0;
    x += off.dx * g;
    y += off.dy * g;
    var w = cw, h = ch;
    final sel = i == _sel;
    final zw0 = min(W - 56, 290.0), zh0 = min(zw0 / _ratio, H * 0.68);
    var angle = 0.0;
    if (sel) {
      final zr = _z.value;
      final m = Curves.easeInOutCubic.transform(_seg(zr, 0.0, 0.6));
      x += (cx - x) * m;
      y += (H * 0.46 - y) * m;
      w = cw + (zw0 - cw) * m;
      h = ch + (zh0 - ch) * m;
      angle = pi * Curves.easeInOutCubic.transform(_seg(zr, 0.62, 1.0));
    }
    final face = angle > pi / 2;
    final read = _read.contains(i);
    return Positioned(
      key: ValueKey('card$i'),
      left: x - w / 2,
      top: y - h / 2,
      width: w,
      height: h,
      child: GestureDetector(
        onTap: () => _select(i),
        onPanStart: (_) {
          if (_sel == -1) setState(() => _top = i);
        },
        onPanUpdate: (d) {
          if (_sel != -1) return;
          setState(() => _off[i] = (_off[i] ?? Offset.zero) + d.delta);
        },
        onPanEnd: (d) {
          if (_sel != -1) return;
          final o = _off[i] ?? Offset.zero;
          final p = Offset(ax + o.dx, ay + o.dy);
          final fast = d.velocity.pixelsPerSecond.distance > 1300;
          if (fast || p.dx < -20 || p.dx > W + 20 || p.dy < -20 || p.dy > H + 40) {
            setState(() {
              _off[i] = o + d.velocity.pixelsPerSecond * 0.3;
              _gone.add(i);
            });
          }
        },
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0013)
            ..rotateZ(rot)
            ..rotateY(angle),
          child: face
              ? Transform(alignment: Alignment.center, transform: Matrix4.identity()..rotateY(pi), child: FittedBox(fit: BoxFit.fill, child: SizedBox(width: 290, height: 290 / _ratio, child: _face(_r[i], true))))
              : Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: read ? Border.all(color: const Color(0xFF4ADE80), width: 2) : null,
                    boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 10)],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Stack(fit: StackFit.expand, children: [
                      Image.asset('assets/card_back.webp', fit: BoxFit.cover),
                      if (read) const ColoredBox(color: Color(0x3322C55E)),
                    ]),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _face(Map<String, dynamic> r, bool full) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: const Color(0xFF111113),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x33ECE8DF)),
        boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 14)],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_tr(r['n']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 17)),
        const SizedBox(height: 2),
        Text(_tr(r['r']), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Th.muted, fontSize: 11.5, fontWeight: FontWeight.w600)),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('\u201C', style: TextStyle(color: Color(0xFF4ADE80), fontSize: 56, height: 0.9, fontWeight: FontWeight.w900)),
                Text(_tr(r['q']), style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.6)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
