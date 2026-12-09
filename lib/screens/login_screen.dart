import 'package:flutter/material.dart';
import '../api.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets.dart';
import '../particle_logo.dart';

/// Screen 1: the website's welcome splash, then the login card (same background, glass, cream button).
class LoginScreen extends StatefulWidget {
  final VoidCallback onDone;
  const LoginScreen({super.key, required this.onDone});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _u = TextEditingController();
  final _p = TextEditingController();
  bool _busy = false, _show = false, _splash = true;
  String _err = '';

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
    _u.dispose();
    _p.dispose();
    super.dispose();
  }

  void _soon() => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('soon'))));

  Widget _bg() {
    return Stack(fit: StackFit.expand, children: [
      Image.asset('assets/welcome_bg.jpg', fit: BoxFit.cover, alignment: Alignment.topCenter),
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

  Widget _field(TextEditingController c, String label, {bool pass = false}) {
    return TextField(
      controller: c,
      obscureText: pass && !_show,
      autofillHints: [pass ? AutofillHints.password : AutofillHints.username],
      textInputAction: pass ? TextInputAction.done : TextInputAction.next,
      keyboardType: pass ? TextInputType.visiblePassword : TextInputType.emailAddress,
      onSubmitted: pass ? (_) => _go() : null,
      onChanged: pass ? null : (_) => setState(() {}),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.start,
      style: const TextStyle(color: Th.cream, fontSize: 16),
      decoration: InputDecoration(
        hintText: label,
        suffixText: (!pass && c.text.trim().isNotEmpty && !c.text.contains('@')) ? '@thabit.com' : null,
        suffixStyle: const TextStyle(color: Color(0xB3ECE8DF), fontSize: 15),
        hintStyle: const TextStyle(color: Color(0x99ECE8DF)),
        filled: true,
        fillColor: const Color(0x14FFFFFF),
        contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 22),
        suffixIcon: pass
            ? IconButton(
                icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Th.cream),
                onPressed: () => setState(() => _show = !_show),
              )
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: Color(0x2EFFFFFF))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: Color(0x2EFFFFFF))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: Th.cream, width: 1.4)),
      ),
    );
  }

  Widget _splashView() {
    return Column(children: [
      const Spacer(flex: 5),
      Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        Positioned.fill(child: Transform.scale(scale: 1.6, child: const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0xA6000000), Color(0x00000000)], stops: [0.2, 1]))))),
        Column(mainAxisSize: MainAxisSize.min, children: [
      Text(t('welcome_in'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(blurRadius: 18, color: Colors.black), Shadow(blurRadius: 4, color: Colors.black87)])),
      const SizedBox(height: 14),
      Row(mainAxisAlignment: MainAxisAlignment.center, textDirection: TextDirection.ltr, children: [
        const ParticleLogo(size: 96),
        Container(width: 1.5, height: 62, margin: const EdgeInsets.symmetric(horizontal: 16), color: const Color(0x66FFFFFF)),
        SizedBox(width: 190, child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(isAr ? 'ثابت' : 'Thabit', style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w900, color: Th.cream, height: 1.1, shadows: [Shadow(blurRadius: 22, color: Colors.black), Shadow(blurRadius: 5, color: Colors.black87)])))),
      ]),
      const SizedBox(height: 14),
      Text(t('slogan'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: Colors.white, shadows: [Shadow(blurRadius: 18, color: Colors.black), Shadow(blurRadius: 4, color: Colors.black87)])),
        ]),
      ]),
      const Spacer(flex: 6),
      GestureDetector(
        onTap: () => setState(() => _splash = false),
        child: Glass(
          radius: 30,
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: SizedBox(width: double.infinity, child: Text(t('ready'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Th.cream))),
        ),
      ),
      const SizedBox(height: 14),
      const Text('v0.3.3', style: TextStyle(fontSize: 12, color: Color(0x80ECE8DF))),
      const SizedBox(height: 14),
    ]);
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
            _field(_u, t('user')),
            const SizedBox(height: 16),
            _field(_p, t('pass'), pass: true),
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
        const SizedBox(height: 24),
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
        ]),
      ),
    );
  }
}
