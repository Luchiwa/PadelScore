import 'package:flutter/material.dart';

const kBg = Color(0xFF0B1220);
const kCard = Color(0xFF141D2E);
const kCard2 = Color(0xFF1C2740);
const kLine = Color(0xFF26334D);
const kText = Color(0xFFF2F5FA);
const kMuted = Color(0xFF9AA7BD);

/// Couleur d'accent de l'appli (boutons, victoires).
const kAccent = Color(0xFF4DA3FF);

/// Couleur des défaites.
const kLoss = Color(0xFFFF9A62);

const kCondensed = 'BarlowCondensed';

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: kAccent,
    brightness: Brightness.dark,
  ).copyWith(primary: kAccent, onPrimary: kBg, surface: kBg, onSurface: kText);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
    fontFamily: 'Barlow',
    appBarTheme: const AppBarTheme(
      backgroundColor: kBg,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: kCondensed,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: kText,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: kCard,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kLine),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kAccent, width: 1.5),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: kCard,
      indicatorColor: kCard2,
      height: 72,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: states.contains(WidgetState.selected) ? kAccent : kMuted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? kAccent : kMuted,
        ),
      ),
    ),
  );
}
