import 'package:flutter/material.dart';
import '../api.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets.dart';
import '../particle_logo.dart';
import '../sky.dart';
import '../eye.dart';
import '../review_deck.dart';
import 'dart:async';
import 'dart:ui' as ui;

/// Screen 1: the website's welcome splash, then the login card (same background, glass, cream button).
class LoginScreen extends StatefulWidget {
  final VoidCallback onDone;
  const LoginScreen({super.key, required this.onDone});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  final _u = TextEditingController();
  final _p = TextEditingController();
  bool _busy = false, _show = false, _splash = true;
  String _err = '';
  int _ustate = 0; // 0 idle, 2 found
  Timer? _deb;
  final _pf = FocusNode();
  late final AnimationController _blur = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 4400))..forward();
  late final AnimationController _veil = AnimationController(vsync: this, duration: const Duration(milliseconds: 650), reverseDuration: const Duration(milliseconds: 500));
  final ValueNotifier<String> _hint = ValueNotifier<String>('');
  bool _deckOpen = false;
  bool _alive = true;

  @override
  void initState() {
    super.initState();
    _hintLoop();
  }

  /// Placeholder that types "your name @thabit.com" letter by letter, then disappears, and repeats every ~5 s while nothing is typed.
  Future<void> _hintLoop() async {
    const full = 'your name @thabit.com';
    await Future.delayed(const Duration(milliseconds: 1200));
    while (_alive) {
      if (_splash || _u.text.isNotEmpty) {
        _hint.value = '';
        await Future.delayed(const Duration(milliseconds: 600));
        continue;
      }
      for (var i = 1; i <= full.length && _alive; i++) {
        if (_u.text.isNotEmpty) break;
        _hint.value = full.substring(0, i);
        await Future.delayed(const Duration(milliseconds: 75));
      }
      await Future.delayed(const Duration(milliseconds: 1100));
      _hint.value = '';
      await Future.delayed(const Duration(milliseconds: 5000));
    }
  }

  Future<void> _ready() async {
    if (_veil.isAnimating) return;
    await _veil.forward();
    if (!mounted) return;
    setState(() => _splash = false);
    await _veil.reverse();
  }

  Future<void> _openDeck() async {
    FocusScope.of(context).unfocus();
    setState(() => _deckOpen = true);
    await showReviewDeck(context);
    if (mounted) setState(() => _deckOpen = false);
  }

  Future<void> _go() async {
    final u = _u.text.trim(), p = _p.text;
    if (u.isEmpty || p.isEmpty) {
      setState(() => _err = 'empty');
      return;
    }
    setState(() {
      _busy = true;
      _err = '';
    });
    // staff (admin / trainer) are checked first with their email; everyone else is a trainee
    final st = await staffLogin(u.contains('@') ? u : '$u@thabit.com', p);
    if (!mounted) return;
    if (st != null) {
      widget.onDone();
      return;
    }
    final r = await login(u, p);
    if (!mounted) return;
    if (r.ok) {
      await Session.save(r.token, r.profile);
      widget.onDone();
    } else {
      setState(() {
        _busy = false;
        _err = r.kind;
      });
    }
  }

  @override
  void dispose() {
    _alive = false;
    _hint.dispose();
    _intro.dispose();
    _veil.dispose();
    _deb?.cancel();
    _blur.dispose();
    _pf.dispose();
    _u.dispose();
    _p.dispose();
    super.dispose();
  }

  void _onUser(String v) {
    _deb?.cancel();
    final u = v.trim();
    if (_ustate != 0) setState(() => _ustate = 0);
    if (!RegExp(r'^[A-Za-z0-9._-]{4,}$').hasMatch(u)) return;
    _deb = Timer(const Duration(milliseconds: 400), () async {
      final ok = await usernameExists(u);
      if (!mounted || _u.text.trim() != u) return;
      if (ok) {
        setState(() => _ustate = 2);
        _pf.requestFocus();
      }
    });
  }

  void _toggleEye() {
    setState(() => _show = !_show);
    if (_show) {
      _blur.forward(from: 0);
    } else {
      _blur.reverse();
    }
  }

  void _soon() => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('soon'))));

  Widget _bg() {
    return Stack(fit: StackFit.expand, children: [
      Image.asset('assets/welcome_bg.jpg', fit: BoxFit.cover, alignment: Alignment.topCenter),
      const Sky(),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: _splash
                ? const [Color(0x59000000), Color(0x14000000), Color(0x40000000), Color(0xD9000000)]
                : const [Color(0x73000000), Color(0x66000000), Color(0x73000000), Color(0xE6000000)],
            stops: const [0, 0.35, 0.65, 1],
          ),
        ),
      ),
    ]);
  }

  InputDecoration _dec(String hint, {String? suffixText, Widget? suffix, Color? border}) {
    final bc = border ?? const Color(0x2EFFFFFF);
    OutlineInputBorder ob(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide(color: c, width: w));
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0x99ECE8DF)),
      filled: true,
      fillColor: const Color(0x14FFFFFF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 22),
      suffixText: suffixText,
      suffixStyle: const TextStyle(color: Color(0xFF4ADE80), fontSize: 15, fontWeight: FontWeight.w700),
      suffixIcon: suffix,
      border: ob(bc, border == null ? 1 : 1.6),
      enabledBorder: ob(bc, border == null ? 1 : 1.6),
      focusedBorder: ob(border ?? Th.cream, 1.6),
    );
  }

  Widget _userField() {
    final found = _ustate == 2;
    return TextField(
      controller: _u,
      autofillHints: const [AutofillHints.username],
      textInputAction: TextInputAction.next,
      keyboardType: TextInputType.emailAddress,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.start,
      autocorrect: false,
      enableSuggestions: false,
      onChanged: _onUser,
      showCursor: false,
      onSubmitted: (_) => _pf.requestFocus(),
      style: const TextStyle(color: Th.cream, fontSize: 16),
      decoration: _dec(t('user'), suffixText: found ? '@thabit.com' : null, border: found ? const Color(0xFF4ADE80) : null),
    );
  }

  Widget _userFieldAnimated() {
    return ValueListenableBuilder<String>(
      valueListenable: _hint,
      builder: (context, h, _) {
        final found = _ustate == 2;
        return TextField(
          controller: _u,
          autofillHints: const [AutofillHints.username],
          textInputAction: TextInputAction.next,
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.start,
          autocorrect: false,
          enableSuggestions: false,
          showCursor: false,
          onChanged: _onUser,
          onSubmitted: (_) => _pf.requestFocus(),
          style: const TextStyle(color: Th.cream, fontSize: 16),
          decoration: _dec(h.isEmpty ? ' ' : h, suffixText: found ? '@thabit.com' : null, border: found ? const Color(0xFF4ADE80) : null).copyWith(hintTextDirection: TextDirection.ltr),
        );
      },
    );
  }

  /// Blur only the typed text, not the field border: the TextField is rendered twice would be heavy,
  /// so the whole field is blurred through a clip-free ImageFiltered and the decoration is drawn above it.
  Widget _passBlurred() {
    return AnimatedBuilder(
      animation: _blur,
      builder: (context, child) {
        const steps = [8.0, 6.0, 4.5, 3.0, 2.0, 1.0, 0.0];
        final v = _blur.value; // 0 hidden .. 1 clear
        final idx = (v * (steps.length - 1)).round();
        final sigma = _p.text.isEmpty ? 0.0 : steps[steps.length - 1 - idx];
        return Stack(children: [
          // text layer (blurred)
          ImageFiltered(
            enabled: sigma > 0.01,
            imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.decal),
            child: _passText(),
          ),
          // border + eye above, no blur
          Positioned.fill(child: IgnorePointer(child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0x2EFFFFFF)))))),
          PositionedDirectional(end: 4, top: 0, bottom: 0, child: EyeButton(shown: _show, enabled: _p.text.isNotEmpty, onTap: _toggleEye)),
        ]);
      },
    );
  }

  Widget _passText() {
    return TextField(
      controller: _p,
      focusNode: _pf,
      autofillHints: const [AutofillHints.password],
      textInputAction: TextInputAction.done,
      keyboardType: TextInputType.visiblePassword,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.start,
      autocorrect: false,
      enableSuggestions: false,
      onSubmitted: (_) => _go(),
      onChanged: (_) => setState(() {}),
      style: const TextStyle(color: Th.cream, fontSize: 17, letterSpacing: 1.2),
      decoration: _dec(t('pass')).copyWith(contentPadding: const EdgeInsetsDirectional.fromSTEB(22, 22, 58, 22)),
    );
  }

  Widget _splashView() {
    const white = Color(0xFFFFFFFF);
    const sh = [Shadow(blurRadius: 18, color: Colors.black), Shadow(blurRadius: 4, color: Colors.black87)];
    return AnimatedBuilder(
      animation: _intro,
      builder: (context, _) {
        final v = _intro.value;
        double seg(double a, double b) => ((v - a) / (b - a)).clamp(0.0, 1.0);
        final welcome = Curves.easeOut.transform(seg(0.04, 0.2));
        final divH = 62.0 * Curves.easeOut.transform(seg(0.46, 0.58));
        final wm = Curves.easeInOutCubic.transform(seg(0.57, 0.82));
        final slog = Curves.easeOut.transform(seg(0.8, 0.94));
        final btn = Curves.easeOut.transform(seg(0.86, 1.0));
        final wordmark = isAr
            ? Image.asset('assets/wordmark_ar.png', height: 62, filterQuality: FilterQuality.high)
            : const Text('Thabit', style: TextStyle(fontSize: 46, fontWeight: FontWeight.w900, color: Th.cream, height: 1.1, shadows: [Shadow(blurRadius: 22, color: Colors.black), Shadow(blurRadius: 5, color: Colors.black87)]));
        return Column(children: [
          const Spacer(flex: 5),
          Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            Positioned.fill(child: Transform.scale(scale: 1.6, child: const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0x99000000), Color(0x00000000)], stops: [0.2, 1]))))),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Opacity(opacity: welcome, child: Text(t('welcome_in'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white, shadows: sh))),
              const SizedBox(height: 19),
              SizedBox(
                height: 92,
                child: Row(textDirection: TextDirection.ltr, children: [
                  Expanded(child: Align(alignment: Alignment.centerRight, child: ParticleLogo(t: _intro.drive(CurveTween(curve: const Interval(0.0, 0.5))), size: 92))),
                  Container(
                    width: 1.8,
                    height: divH,
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: const BoxDecoration(color: white, boxShadow: [BoxShadow(color: Color(0x66FFFFFF), blurRadius: 6)]),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ClipRect(child: Align(alignment: Alignment.centerLeft, widthFactor: wm, child: wordmark)),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 19),
              Opacity(opacity: slog, child: Text(t('slogan'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: Colors.white, shadows: sh))),
            ]),
          ]),
          const Spacer(flex: 6),
          Opacity(
            opacity: btn,
            child: IgnorePointer(
              ignoring: btn < 0.6,
              child: GestureDetector(
                onTap: _ready,
                child: Glass(
                  radius: 30,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: SizedBox(width: double.infinity, child: Text(t('ready'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Th.cream))),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text('v0.4.1', style: TextStyle(fontSize: 12, color: Color(0x80ECE8DF))),
          const SizedBox(height: 14),
        ]);
      },
    );
  }

  Widget _loginView() {
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 14),
        Glass(
          radius: 30,
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('login_title'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 8),
            Text(t('login_sub'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Color(0xB3ECE8DF))),
            const SizedBox(height: 26),
            _userFieldAnimated(),
            const SizedBox(height: 16),
            _passBlurred(),
            if (_err.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(t(_err), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFF8A8A), fontSize: 13.5)),
            ],
            const SizedBox(height: 18),
            CreamButton(text: t('enter'), onTap: _go, busy: _busy),
          ]),
        ),
        const SizedBox(height: 14),
        Glass(
          radius: 30,
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          child: Column(children: [
            Text(t('not_us'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: CreamButton(text: t('be_us'), onTap: _soon, height: 54)),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: _soon,
                  child: Glass(
                    radius: 22,
                    padding: const EdgeInsets.symmetric(vertical: 17),
                    child: Text(t('peek'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Th.cream)),
                  ),
                ),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 70),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (context, _, __) => Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: true,
        body: Stack(fit: StackFit.expand, children: [
          _bg(),
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                child: Row(textDirection: TextDirection.ltr, children: [
                  if (!_splash) Image.asset('assets/logo_white.png', width: 30, height: 30),
                  const Spacer(),
                  const LangButton(),
                ]),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: AnimatedSwitcher(duration: const Duration(milliseconds: 260), child: KeyedSubtree(key: ValueKey('${_splash}_${lang.value}'), child: _splash ? _splashView() : _loginView())),
                    ),
                  ),
                ),
              ),
            ]),
          ),
          if (!_splash && MediaQuery.of(context).viewInsets.bottom == 0)
            Positioned(left: 0, right: 0, bottom: 0, height: 360, child: ReviewSliver(onTap: _openDeck, hidden: _deckOpen)),
          AnimatedBuilder(
            animation: _veil,
            builder: (context, _) {
              final v = Curves.easeInOut.transform(_veil.value);
              if (v <= 0) return const SizedBox.shrink();
              return Positioned.fill(
                child: IgnorePointer(
                  ignoring: false,
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 24 * v, sigmaY: 24 * v),
                      child: ColoredBox(color: Color.fromRGBO(0, 0, 0, 0.6 * v)),
                    ),
                  ),
                ),
              );
            },
          ),
        ]),
      ),
    );
  }
}
