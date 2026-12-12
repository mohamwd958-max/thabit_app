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
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';
import 'package:flutter/services.dart';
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
  final _uf = FocusNode();
  bool _scrolling = false;
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 4400))..forward();
  late final AnimationController _veil = AnimationController(vsync: this, duration: const Duration(milliseconds: 650), reverseDuration: const Duration(milliseconds: 500));
  final ValueNotifier<String> _hint = ValueNotifier<String>('');
  late final AnimationController _done = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  bool _ok = false;
  bool _deckOpen = false;
  bool _alive = true;

  @override
  void initState() {
    super.initState();
    _loadLast();
    _uf.addListener(() => setState(() {}));
    _pf.addListener(() => setState(() {}));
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

  Future<String?> _askCode() {
    return showGeneralDialog<String>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'code',
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, __) => const _CodeDialog(),
      transitionBuilder: (ctx, a, _, child) => Stack(children: [
        Positioned.fill(child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 16 * a.value, sigmaY: 16 * a.value), child: ColoredBox(color: Color.fromRGBO(0, 0, 0, 0.45 * a.value)))),
        FadeTransition(opacity: a, child: child),
      ]),
    );
  }

  String? _lastUser;

  Future<void> _loadLast() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final u = sp.getString('last_user');
      if (u != null && u.isNotEmpty && mounted) setState(() => _lastUser = u);
    } catch (_) {}
  }

  /// Asked once right after a successful sign-in, before the folding animation.
  static const _vault = FlutterSecureStorage();

  Future<void> _askRemember() async {
    FocusManager.instance.primaryFocus?.unfocus();
    var uu = _u.text.trim();
    if (uu.toLowerCase().endsWith('@thabit.com')) uu = uu.substring(0, uu.length - 11);
    try {
      final sp0 = await SharedPreferences.getInstance();
      if (sp0.getBool('remember') == true && sp0.getString('last_user') == uu) {
        await _vault.write(key: 'pw', value: _p.text); // already agreed: just keep the password fresh
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    final yes = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'remember',
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, _, __) => Material(
        type: MaterialType.transparency,
        child: Center(
          child: Container(
            width: 310,
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
            decoration: BoxDecoration(color: const Color(0xF2141416), borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0x2EFFFFFF))),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(t('remember_q'), textAlign: TextAlign.center, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 19)),
              const SizedBox(height: 8),
              Text(t('remember_sub'), textAlign: TextAlign.center, style: const TextStyle(color: Th.muted, fontSize: 13.5)),
              const SizedBox(height: 20),
              CreamButton(text: t('remember_yes'), onTap: () => Navigator.of(ctx).pop(true)),
              const SizedBox(height: 6),
              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t('remember_no'), style: const TextStyle(color: Th.muted, fontWeight: FontWeight.w700))),
            ]),
          ),
        ),
      ),
      transitionBuilder: (ctx, a, _, child) => Stack(children: [
        Positioned.fill(child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 14 * a.value, sigmaY: 14 * a.value), child: ColoredBox(color: Color.fromRGBO(0, 0, 0, 0.4 * a.value)))),
        FadeTransition(opacity: a, child: child),
      ]),
    );
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool('remember', yes == true);
      if (yes == true) {
        var u = _u.text.trim();
        if (u.toLowerCase().endsWith('@thabit.com')) u = u.substring(0, u.length - 11);
        if (u.isNotEmpty) await sp.setString('last_user', u);
        await _vault.write(key: 'pw', value: _p.text);
      } else {
        await _vault.delete(key: 'pw');
      }
    } catch (_) {}
  }

  Future<void> _celebrate() async {
    await _askRemember();
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _ok = true;
      _busy = false;
    });
    await _done.forward();
    await Future.delayed(const Duration(milliseconds: 400));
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
    final sa = await staffLogin(u.contains('@') ? u : '$u@thabit.com', p);
    if (!mounted) return;
    if (sa.factor != null) {
      final code = await _askCode();
      if (!mounted) return;
      if (code == null) {
        setState(() => _busy = false);
        return;
      }
      final st = await staffMfa(sa.access!, sa.factor!, code);
      if (!mounted) return;
      if (st != null) {
        await _celebrate();
        if (mounted) widget.onDone();
      } else {
        setState(() {
          _busy = false;
          _err = 'bad_code';
        });
      }
      return;
    }
    if (sa.ok != null) {
      await _celebrate();
      if (mounted) widget.onDone();
      return;
    }
    final r = await login(u, p);
    if (!mounted) return;
    if (r.ok) {
      await Session.save(r.token, r.profile);
      await _celebrate();
      if (mounted) widget.onDone();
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
    _done.dispose();
    _veil.dispose();
    _deb?.cancel();
    _freshT?.cancel();
    _revT?.cancel();
    _pf.dispose();
    _uf.dispose();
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

  int _fresh = -1, _revealed = 0, _prevLen = 0;
  Timer? _freshT, _revT;
  late final _fmt = TextInputFormatter.withFunction((o, n) {
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(n.text)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _err = 'pw_en');
      });
      return o;
    }
    return n;
  });

  void _onPass(String v) {
    final n = v.length;
    if (n > _prevLen) {
      _fresh = n - 1;
      _freshT?.cancel();
      _freshT = Timer(const Duration(milliseconds: 650), () {
        if (mounted) setState(() => _fresh = -1);
      });
      if (_show) _revealed = n;
    } else {
      _revealed = _revealed.clamp(0, n);
      _fresh = -1;
    }
    if (n == 0) {
      _show = false;
      _revealed = 0;
    }
    _prevLen = n;
    setState(() {
      if (_err == 'pw_en') _err = '';
    });
  }

  void _toggleEye() {
    if (_p.text.isEmpty) return;
    _revT?.cancel();
    if (_show) {
      setState(() {
        _show = false;
        _revealed = 0;
      });
      return;
    }
    setState(() => _show = true);
    _revT = Timer.periodic(const Duration(milliseconds: 38), (tm) {
      if (!mounted || _revealed >= _p.text.length) {
        tm.cancel();
        return;
      }
      setState(() => _revealed++);
    });
  }

  void _soon() => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('soon'))));

  Widget _bg() {
    return Stack(fit: StackFit.expand, children: [
      Image.asset('assets/welcome_bg.jpg', fit: BoxFit.cover, alignment: Alignment.topCenter),
      const Sky(),
      Image.asset('assets/welcome_fg.png', fit: BoxFit.cover, alignment: Alignment.topCenter),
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

  static const _us = TextStyle(color: Th.cream, fontSize: 16);

  Widget _userFieldAnimated() {
    return ValueListenableBuilder<String>(
      valueListenable: _hint,
      builder: (context, h, _) {
        final found = _ustate == 2;
        final base = (Theme.of(context).textTheme.bodyLarge ?? const TextStyle()).merge(_us);
        final tp = TextPainter(text: TextSpan(text: _u.text, style: base), textDirection: TextDirection.ltr)..layout();
        final field = TextField(
          controller: _u,
          autofillHints: const [AutofillHints.username],
          textInputAction: TextInputAction.next,
          keyboardType: TextInputType.emailAddress,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          autocorrect: false,
          enableSuggestions: false,
          focusNode: _uf,
          cursorColor: Th.cream,
          onChanged: _onUser,
          onSubmitted: (_) => _pf.requestFocus(),
          style: _us,
          decoration: _dec((h.isEmpty || _uf.hasFocus) ? ' ' : h, border: found ? const Color(0xFF4ADE80) : null).copyWith(hintTextDirection: TextDirection.ltr, contentPadding: const EdgeInsets.fromLTRB(22, 22, 22, 22)),
        );
        final suggest = _uf.hasFocus && _u.text.isEmpty && _lastUser != null;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          field,
          if (found)
            Positioned(
              left: 22 + tp.width,
              top: 0,
              bottom: 0,
              child: IgnorePointer(child: Align(alignment: Alignment.centerLeft, child: Text('@thabit.com', textDirection: TextDirection.ltr, style: base.copyWith(color: const Color(0xFF4ADE80), fontWeight: FontWeight.w700)))),
            ),
        ]),
        if (suggest)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 6),
            child: GestureDetector(
              onTap: () async {
                _u.text = _lastUser!;
                _u.selection = TextSelection.collapsed(offset: _u.text.length);
                _onUser(_u.text);
                String? pw;
                try {
                  pw = await _vault.read(key: 'pw');
                } catch (_) {}
                if (pw != null && pw.isNotEmpty && mounted && !_busy) {
                  _p.text = pw;
                  _go();
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x33FFFFFF))),
                child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
                  const Icon(Icons.history_rounded, size: 16, color: Th.muted),
                  const SizedBox(width: 6),
                  Text('${_lastUser!}@thabit.com', style: const TextStyle(color: Th.cream, fontSize: 13.5, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
        ]);
      },
    );
  }

  static const _pw = TextStyle(fontFamily: 'monospace', fontSize: 16, letterSpacing: 0, color: Th.cream, fontWeight: FontWeight.w600);

  /// The field itself is transparent text; each typed character is drawn above it and blurred on its own.
  /// A new character shows for a moment, then melts into blur. The eye clears the blur left to right.
  Widget _passBlurred() {
    final txt = _p.text;
    return Stack(children: [
      TextField(
        controller: _p,
        focusNode: _pf,
        autofillHints: const [AutofillHints.password],
        textInputAction: TextInputAction.done,
        keyboardType: TextInputType.visiblePassword,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.left,
        autocorrect: false,
        enableSuggestions: false,
        cursorColor: Th.cream,
        cursorWidth: 1.6,
        inputFormatters: [_fmt],
        onSubmitted: (_) => _go(),
        onChanged: _onPass,
        style: _pw.copyWith(color: Colors.transparent),
        decoration: _dec(t('pass')).copyWith(contentPadding: const EdgeInsets.fromLTRB(66, 22, 22, 22)).copyWith(hintText: ''),
      ),
      if (txt.isEmpty && !_pf.hasFocus) Positioned.fill(child: IgnorePointer(child: Align(alignment: AlignmentDirectional.centerEnd, child: Padding(padding: const EdgeInsets.only(right: 22, left: 66), child: Text(t('pass'), style: const TextStyle(color: Color(0x99ECE8DF), fontSize: 16)))))),
      Positioned.fill(
        child: IgnorePointer(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 66),
              child: ClipRect(
                clipper: _NoClip(),
                child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
                  for (var i = 0; i < txt.length; i++)
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: (i == _fresh || (_show && i < _revealed)) ? 0 : 11),
                      duration: Duration(milliseconds: (_show ? 160 : 240)),
                      builder: (c, sg, _) => ImageFiltered(
                        enabled: sg > 0.05,
                        imageFilter: ui.ImageFilter.blur(sigmaX: sg, sigmaY: sg, tileMode: TileMode.decal),
                        child: Opacity(opacity: sg > 6 ? 0.8 : 1, child: Text(txt[i], style: _pw)),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
      Positioned(left: 4, top: 0, bottom: 0, child: Align(alignment: Alignment.centerLeft, child: EyeButton(shown: _show, enabled: txt.isNotEmpty, onTap: _toggleEye))),
    ]);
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
        final slog = Curves.easeOutCubic.transform(seg(0.84, 1.0));
        final btn = Curves.easeOut.transform(seg(0.9, 1.0));
        final wordmark = isAr
            ? Image.asset('assets/wordmark_ar.png', height: 62, filterQuality: FilterQuality.high)
            : const Text('Thabit', style: TextStyle(fontSize: 46, fontWeight: FontWeight.w900, color: Th.cream, height: 1.1, shadows: [Shadow(blurRadius: 22, color: Colors.black), Shadow(blurRadius: 5, color: Colors.black87)]));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_intro.value < 1) _intro.value = 1;
          },
          child: Column(children: [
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
                    margin: const EdgeInsets.only(left: 16),
                    decoration: const BoxDecoration(color: white, boxShadow: [BoxShadow(color: Color(0x66FFFFFF), blurRadius: 6)]),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ClipRect(child: Align(alignment: Alignment.centerLeft, child: FractionalTranslation(translation: Offset(-(1 - wm), 0), child: Padding(padding: const EdgeInsets.only(left: 16), child: wordmark)))),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: 19),
              Opacity(opacity: slog, child: Transform.translate(offset: Offset(0, 16 * (1 - slog)), child: Text(t('slogan'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: Colors.white, shadows: sh)))),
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
          const Text('v0.5.23', style: TextStyle(fontSize: 12, color: Color(0x80ECE8DF))),
          const SizedBox(height: 14),
        ]),
        );
      },
    );
  }

  bool get _blurOn => !_scrolling && MediaQuery.of(context).viewInsets.bottom == 0;

  Widget _loginView() {
    return AnimatedBuilder(
      animation: _done,
      builder: (context, _) {
        final d = _done.value;
        double sg(double a, double b) => Curves.easeInOutCubic.transform(((d - a) / (b - a)).clamp(0.0, 1.0));
        final notUs = sg(0, 0.15), f1 = sg(0.1, 0.38), f2 = sg(0.18, 0.46), up = sg(0.28, 0.55), card = sg(0.6, 0.88), chk = sg(0.82, 1.0);
        Widget fold(double f, Widget c) => !_ok ? c : Opacity(opacity: (1 - f).clamp(0.0, 1.0), child: Transform.scale(scaleX: max(0.001, 1 - f), alignment: Alignment.centerRight, child: c));
        return Stack(alignment: Alignment.center, children: [
          _wrapOp(
            _ok,
            (1 - card).clamp(0.0, 1.0),
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n is ScrollStartNotification && !_scrolling) setState(() => _scrolling = true);
                if (n is ScrollEndNotification && _scrolling) setState(() => _scrolling = false);
                return false;
              },
              child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(18, MediaQuery.of(context).padding.top + 58, 18, 0),
              physics: _ok ? const NeverScrollableScrollPhysics() : null,
              child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 14),
                _wrapScale(
                  _ok,
                  max(0.001, 1 - card * 0.7),
                  max(0.001, 1 - card),
                  Glass(
                    blur: _blurOn,
                    radius: 30,
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Transform.translate(
                        offset: Offset(0, -150 * up),
                        child: Column(children: [
                          Text(t('login_title'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
                          const SizedBox(height: 8),
                          Text(t('login_sub'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Color(0xB3ECE8DF))),
                        ]),
                      ),
                      const SizedBox(height: 26),
                      IgnorePointer(ignoring: _ok, child: fold(f1, _userFieldAnimated())),
                      const SizedBox(height: 16),
                      IgnorePointer(ignoring: _ok, child: fold(f2, _passBlurred())),
                      if (_err.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(t(_err), textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFF8A8A), fontSize: 13.5)),
                      ],
                      const SizedBox(height: 18),
                      Transform.translate(offset: Offset(0, 150 * up), child: CreamButton(text: t('enter'), onTap: _ok ? null : _go, busy: _busy)),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                _wrapOp(
                  _ok,
                  1 - notUs,
                  Transform.translate(
                    offset: Offset(0, 70 * notUs),
                    child: Glass(
                      blur: _blurOn,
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
                                blur: _blurOn,
                                radius: 22,
                                padding: const EdgeInsets.symmetric(vertical: 17),
                                child: Text(t('peek'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Th.cream)),
                              ),
                            ),
                          ),
                        ]),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 70),
              ]),
              ),
            ),
            ),
            ),
          ),
          if (chk > 0)
            IgnorePointer(
              child: Opacity(
                opacity: chk,
                child: Transform.scale(
                  scale: 0.5 + 0.5 * Curves.elasticOut.transform(chk),
                  child: Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x2622C55E), border: Border.all(color: const Color(0xFF4ADE80), width: 2.5), boxShadow: const [BoxShadow(color: Color(0x6622C55E), blurRadius: 30)]),
                    child: const Icon(Icons.check_rounded, color: Color(0xFF4ADE80), size: 64),
                  ),
                ),
              ),
            ),
        ]);
      },
    );
  }

  Widget _header() {
    final top = MediaQuery.of(context).padding.top;
    final row = Padding(
      padding: EdgeInsets.fromLTRB(18, top, 18, 0),
      child: SizedBox(
        height: 52,
        child: Row(textDirection: TextDirection.ltr, children: [
          if (!_splash) Image.asset('assets/logo_white.png', width: 30, height: 30),
          const Spacer(),
          const LangButton(),
        ]),
      ),
    );
    if (_splash) return row;
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: const BoxDecoration(color: Color(0x4D000000), border: Border(bottom: BorderSide(color: Color(0x1FFFFFFF)))),
          child: row,
        ),
      ),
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
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child: KeyedSubtree(
                key: ValueKey('${_splash}_${lang.value}'),
                child: _splash
                    ? SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 52, 18, 0),
                          child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: _splashView())),
                        ),
                      )
                    : _loginView(),
              ),
            ),
          ),
          Positioned(left: 0, right: 0, top: 0, child: _header()),
          if (!_splash && !_ok && MediaQuery.of(context).viewInsets.bottom == 0)
            Positioned(left: 0, right: 0, bottom: 0, height: 280, child: ReviewSliver(onTap: _openDeck, hidden: _deckOpen)),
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

class _NoClip extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => Rect.fromLTWH(-200, -200, size.width + 400, size.height + 400);
  @override
  bool shouldReclip(covariant CustomClipper<Rect> old) => false;
}

Widget _wrapOp(bool on, double o, Widget c) => on ? Opacity(opacity: o, child: c) : c;
Widget _wrapScale(bool on, double sx, double sy, Widget c) => on ? Transform.scale(scaleX: sx, scaleY: sy, child: c) : c;

/// Small centred pop-up asking for the authenticator code. Back (button or system gesture) returns to the
/// login page untouched. When you come back from the authenticator app, a 6-digit code on the clipboard is picked up.
class _CodeDialog extends StatefulWidget {
  const _CodeDialog();
  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> with WidgetsBindingObserver {
  final _c = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.dispose();
    super.dispose();
  }

  String _digits(String v) => v.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}').replaceAll(RegExp(r'\D'), '');

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _fromClipboard();
  }

  Future<void> _fromClipboard() async {
    try {
      final d = await Clipboard.getData('text/plain');
      final v = _digits(d?.text ?? '');
      if (v.length == 6 && mounted) Navigator.of(context).pop(v);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: Container(
          width: 310,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          decoration: BoxDecoration(color: const Color(0xF2141416), borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0x2EFFFFFF))),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(width: 34, height: 34, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x33FFFFFF))), child: const Icon(Icons.arrow_back_ios_new_rounded, size: 15, color: Th.cream)),
              ),
            ),
            const SizedBox(height: 6),
            Text(t('mfa_title'), textAlign: TextAlign.center, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 20)),
            const SizedBox(height: 6),
            Text(t('mfa_sub'), textAlign: TextAlign.center, style: const TextStyle(color: Th.muted, fontSize: 13.5)),
            const SizedBox(height: 16),
            TextField(
              controller: _c,
              autofocus: true,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              cursorColor: Th.cream,
              style: const TextStyle(color: Th.cream, fontSize: 26, letterSpacing: 8, fontWeight: FontWeight.w800),
              decoration: const InputDecoration(counterText: '', hintText: '000000', hintStyle: TextStyle(color: Color(0x55ECE8DF))),
              onChanged: (v) {
                final d = _digits(v);
                if (d.length == 6) Navigator.of(context).pop(d);
              },
            ),
          ]),
        ),
      ),
    );
  }
}
