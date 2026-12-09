import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colors copied from the web platform's dark theme (home.html `body{--bg:...}`).
class Th {
  static const bg = Color(0xFF000000);
  static const card = Color(0xFF141416);
  static const line = Color(0xFF26262A);
  static const line2 = Color(0xFF3A3A40);
  static const field = Color(0xFF19191C);
  static const ink = Color(0xFFF4F4F5);
  static const onInk = Color(0xFF0C0C0C);
  static const muted = Color(0xFFA1A1AA);
  static const chip = Color(0xFF232327);
  static const acc = Color(0xFFFBBF24);
  static const cream = Color(0xFFECE8DF);
  static const pill = Color(0xFF1F1F24);
  static const danger = Color(0xFFEF4444);

  static const r = 12.0; // field / button radius
  static const rCard = 16.0;
  static const gap = 12.0;
}

ThemeData buildTheme(bool ar) {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  final tt = GoogleFonts.cairoTextTheme(base.textTheme); // same font in both languages so switching never reflows
  return base.copyWith(
    scaffoldBackgroundColor: Th.bg,
    textTheme: tt.apply(bodyColor: Th.ink, displayColor: Th.ink),
    colorScheme: const ColorScheme.dark(primary: Th.ink, onPrimary: Th.onInk, surface: Th.card, secondary: Th.acc),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Th.pill,
      contentTextStyle: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0x24FFFFFF))),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Th.field,
      labelStyle: const TextStyle(color: Th.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Th.r), borderSide: const BorderSide(color: Th.line2)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Th.r), borderSide: const BorderSide(color: Th.line2)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Th.r), borderSide: const BorderSide(color: Th.ink, width: 1.4)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Th.ink,
        foregroundColor: Th.onInk,
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Th.r)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Th.ink,
        minimumSize: const Size.fromHeight(50),
        side: const BorderSide(color: Th.line2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Th.r)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
  );
}
