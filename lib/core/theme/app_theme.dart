import 'package:flutter/material.dart';

// Color names retained for compatibility with existing functional screens.
// PrintLabs uses a restrained ink-and-mint palette.
const brandInk = Color(0xff0D1620);
const brandAccent = Color(0xff43CEB2);
const brandTeal = Color(0xff147A67);
const ink = brandInk, violet = brandInk;
const mint = Color(0xffDDEEEA), navy = brandInk;
const orange = Color(0xffB45309), cream = Color(0xffFFFFFF);
const canvasGrey = Color(0xffF3F6F6), referenceBlue = Color(0xff0069FF);
const successGreen = Color(0xff05AB56);
ThemeData buildTheme(bool dark) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: brandTeal,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: dark ? const Color(0xffE1F8F2) : brandInk,
        onPrimary: dark ? brandInk : Colors.white,
        surface: dark ? const Color(0xff1B2730) : Colors.white,
        onSurface: dark ? const Color(0xffF3F7F7) : brandInk,
        onSurfaceVariant: dark
            ? const Color(0xffB4C3C8)
            : const Color(0xff65727A),
        outline: dark ? const Color(0xff65727A) : const Color(0xffA2AFB4),
        outlineVariant: dark
            ? const Color(0xff384951)
            : const Color(0xffDDE5E5),
        primaryContainer: dark
            ? const Color(0xff234E47)
            : const Color(0xffDDEEEA),
        onPrimaryContainer: dark ? Colors.white : Colors.black,
        secondaryContainer: dark
            ? const Color(0xff28423F)
            : const Color(0xffDDEEEA),
      );
  final base = ThemeData(brightness: scheme.brightness, fontFamily: 'Inter');
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide.none,
  );
  return ThemeData(
    fontFamily: 'Inter',
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? const Color(0xff101B24) : canvasGrey,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xff18252E) : const Color(0xffFFFFFF),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: scheme.onSurface,
        fontFamily: 'Inter',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -.6,
      ),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.primary),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: scheme.onSurface),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primaryContainer,
      elevation: 0,
      height: 68,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    textTheme: base.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
      fontFamily: 'Inter',
    ),
  );
}
