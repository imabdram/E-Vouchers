import 'package:flutter/material.dart';

/// The E-voucher palette: warm paper background, deep navy ink, one red accent
/// for money, and gold/green/violet for the report highlights.
class AppColors {
  static const bg = Color(0xFFF4F5F7);
  static const surface = Colors.white;
  static const ink = Color(0xFF0F1B2A);
  static const inkSoft = Color(0xFF243447);
  static const muted = Color(0xFF73808F);
  static const line = Color(0xFFE7EAEF);

  static const brand = Color(0xFFE11929);
  static const brandDark = Color(0xFFB00F1D);
  static const brandSoft = Color(0xFFFDE8EA);
  static const brandSoftDarker = Color(0xFFF6C9CE);

  static const green = Color(0xFF0E8A62);
  static const greenSoft = Color(0xFFE3F4EC);

  static const gold = Color(0xFFB57A14);
  static const goldSoft = Color(0xFFFBF1D9);

  static const violet = Color(0xFF5B53C8);
  static const violetSoft = Color(0xFFEDECFB);

  static const heroStart = Color(0xFFD81E2C);
  static const heroEnd = Color(0xFF9C1220);
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.brand,
    primary: AppColors.brand,
    brightness: Brightness.light,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    visualDensity: VisualDensity.adaptivePlatformDensity,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      foregroundColor: AppColors.ink,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(color: AppColors.muted, fontSize: 13.5),
      prefixIconColor: AppColors.muted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.brand, width: 1.4),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.line,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

/// Small typographic helpers used across the screens.
class AppText {
  static const label = TextStyle(
    fontSize: 10.5,
    letterSpacing: 1.1,
    fontWeight: FontWeight.w700,
    color: AppColors.muted,
  );

  static const sectionTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
  );

  static const body = TextStyle(fontSize: 13.5, color: AppColors.ink);
  static const caption = TextStyle(fontSize: 12, color: AppColors.muted);
}
