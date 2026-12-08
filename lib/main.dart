import 'package:flutter/material.dart';
import 'api.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'updater.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ThabitApp());
}

class ThabitApp extends StatelessWidget {
  const ThabitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (context, l, _) => MaterialApp(
        title: 'Thabit',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(l == 'ar'),
        builder: (context, child) => Directionality(
          textDirection: l == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          child: child!,
        ),
        home: const _Gate(),
      ),
    );
  }
}

/// Opens Home if a saved session exists, otherwise the login screen.
class _Gate extends StatefulWidget {
  const _Gate();
  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  late Future<(String, Map<String, dynamic>)?> _s = Session.load();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Future.delayed(const Duration(seconds: 2), () {
          if (mounted) checkForUpdate(context);
        }));
  }

  void _refresh() => setState(() => _s = Session.load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(String, Map<String, dynamic>)?>(
      future: _s,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator(color: Th.ink)));
        }
        final s = snap.data;
        if (s == null) return LoginScreen(onDone: _refresh);
        return HomeScreen(profile: s.$2, onLogout: () async {
          await Session.clear();
          _refresh();
        });
      },
    );
  }
}
