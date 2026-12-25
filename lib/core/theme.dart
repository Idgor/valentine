import 'package:flutter/material.dart';

const accent = Color(0xFFA6A2FF);
const panel = Color(0xFF191C27);
const muted = Color(0xFFA0A5B9);
const canvas = Color(0xFF0B0D14);
const mint = Color(0xFF62E8C6);

ThemeData get controllerTheme {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: accent,
        brightness: Brightness.dark,
      ).copyWith(
        primary: accent,
        onPrimary: const Color(0xFF151329),
        secondary: mint,
        surface: canvas,
        surfaceContainer: panel,
        surfaceContainerLow: panel,
        surfaceContainerHigh: const Color(0xFF202332),
        onSurface: Colors.white,
        onSurfaceVariant: muted,
        outlineVariant: const Color(0xFF2B2E3E),
      );
  final base = ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: canvas,
    useMaterial3: true,
  );
  const label = TextStyle(
    fontWeight: FontWeight.w600,
    fontSize: 16,
    letterSpacing: -0.25,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineSmall: const TextStyle(
        fontSize: 26,
        letterSpacing: -0.9,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: const TextStyle(
        fontSize: 20,
        letterSpacing: -0.5,
        fontWeight: FontWeight.bold,
      ),
      titleMedium: label,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: canvas,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
    ),
    cardTheme: CardThemeData(
      color: panel,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: shape,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(56, 50),
        textStyle: label,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: shape,
      backgroundColor: const Color(0xFF343749),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 15),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: panel,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: accent,
      subtitleTextStyle: TextStyle(color: muted, fontSize: 14),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: Colors.white,
      unselectedLabelColor: muted,
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: Colors.transparent,
      indicator: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        color: panel,
      ),
      splashBorderRadius: BorderRadius.circular(15),
    ),
  );
}
