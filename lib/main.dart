import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'notify.dart';
import 'screens/home_screen.dart';
import 'screens/admin_screen.dart';
import 'screens/login_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'updater.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await GoogleFonts.pendingFonts([
      GoogleFonts.cairo(fontWeight: FontWeight.w600),
      GoogleFonts.cairo(fontWeight: FontWeight.w700),
      GoogleFonts.cairo(fontWeight: FontWeight.w800),
      GoogleFonts.cairo(fontWeight: FontWeight.w900),
    ]).timeout(const Duration(seconds: 4));
  } catch (_) {}
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.black,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  try {
    final sp = await SharedPreferences.getInstance();
    if (sp.getBool('remember') == false) {
      await Session.clear();
      await StaffStore.clear();
    }
  } catch (_) {}
  await initLang();
  await Notify.init();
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
  late Future<(StaffSession?, (String, Map<String, dynamic>)?)> _s = _load();

  static Future<(StaffSession?, (String, Map<String, dynamic>)?)> _load() async => (await StaffStore.load(), await Session.load());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Future.delayed(const Duration(seconds: 2), () {
          if (mounted) checkForUpdate(context);
        }));
  }

  void _refresh() => setState(() => _s = _load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(StaffSession?, (String, Map<String, dynamic>)?)>(
      future: _s,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator(color: Th.ink)));
        }
        final staff = snap.data?.$1, s = snap.data?.$2;
        if (staff != null) {
          return AdminScreen(session: staff, onLogout: () async {
            await StaffStore.clear();
            _refresh();
          });
        }
        if (s == null) return LoginScreen(onDone: _refresh);
        return HomeScreen(profile: s.$2, onLogout: () async {
          await Session.clear();
          _refresh();
        });
      },
    );
  }
}
