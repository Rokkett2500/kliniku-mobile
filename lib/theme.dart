import 'package:flutter/material.dart';

/// Palet warna KLINIKU yang dipakai konsisten di seluruh aplikasi.
class KColors {
  static const Color primary = Color(0xFF6D314F);
  static const Color primaryDark = Color(0xFF55233C);
  static const Color background = Color(0xFFFFF7FA);
  static const Color surface = Colors.white;
  static const Color inputFill = Color(0xFFFCE3EE);
  static const Color accentSoft = Color(0xFFF8D6E6);
  static const Color accent = Color(0xFFFBCDE4);
  static const Color text = Color(0xFF1F1A1D);
  static const Color textSoft = Color(0xFF2D2428);
  static const Color muted = Color(0xFF7E7379);
  static const Color border = Color(0xFFF2CEDD);
  static const Color success = Color(0xFF059669);
  static const Color successBg = Color(0xFFEAFBF3);
  static const Color successBorder = Color(0xFFA7F3D0);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerBg = Color(0xFFFFD6D6);
  static const Color warning = Color(0xFFE11D48);
}

ThemeData buildKlinikuTheme() {
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: KColors.primary,
    primary: KColors.primary,
    secondary: KColors.accent,
    surface: KColors.surface,
    error: KColors.danger,
  );

  final ThemeData base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: KColors.background,
  );

  final OutlineInputBorder defaultBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide.none,
  );

  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: KColors.background,
      foregroundColor: KColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: KColors.text,
      displayColor: KColors.text,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KColors.inputFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      hintStyle: const TextStyle(color: Color(0xFFA89DA4), fontSize: 13.5),
      border: defaultBorder,
      enabledBorder: defaultBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: KColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: KColors.danger, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: KColors.danger, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: KColors.text,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFFF0E3EA), thickness: 1),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: KColors.primary),
  );
}
