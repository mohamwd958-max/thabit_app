import 'package:flutter/material.dart';
import '../api.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets.dart';

/// Screen 1: login. Leads to Home (and, later, the Placement test).
class LoginScreen extends StatefulWidget {
  final VoidCallback onDone;
  const LoginScreen({super.key, required this.onDone});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _u = TextEditingController();
  final _p = TextEditingController();
  bool _busy = false, _show = false;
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

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (context, _, __) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(alignment: AlignmentDirectional.centerEnd, child: LangButton()),
                    const SizedBox(height: 28),
                    Center(child: Image.asset(Theme.of(context).brightness == Brightness.dark ? 'assets/logo_white.png' : 'assets/logo_black.png', width: 120, height: 120)),
                    const SizedBox(height: 10),
                    Text(t('app'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    Text(t('tagline'), textAlign: TextAlign.center, style: const TextStyle(color: Th.muted, fontSize: 14)),
                    const SizedBox(height: 28),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Th.card,
                        borderRadius: BorderRadius.circular(Th.rCard),
                        border: Border.all(color: Th.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _u,
                            autofillHints: const [AutofillHints.username],
                            textInputAction: TextInputAction.next,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(labelText: t('user')),
                          ),
                          const SizedBox(height: Th.gap),
                          TextField(
                            controller: _p,
                            obscureText: !_show,
                            autofillHints: const [AutofillHints.password],
                            onSubmitted: (_) => _go(),
                            decoration: InputDecoration(
                              labelText: t('pass'),
                              suffixIcon: IconButton(
                                icon: Icon(_show ? Icons.visibility_off : Icons.visibility, color: Th.muted),
                                onPressed: () => setState(() => _show = !_show),
                              ),
                            ),
                          ),
                          if (_err.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(t(_err), style: const TextStyle(color: Th.danger, fontSize: 13)),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _busy ? null : _go,
                            child: _busy
                                ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Th.onInk))
                                : Text(t('login')),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton(
                      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('soon')))),
                      child: Text(t('placement')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
