import 'package:flutter/material.dart';

/// RENOVA visual identity: construction blue, signal amber and confident
/// accents. The palette is intentionally vivid while preserving readable
/// contrast for long work sessions and outdoor site use.
abstract final class RenovaTheme {
  static const navy = Color(0xFF123B78);
  static const deepNavy = Color(0xFF071B36);
  static const gold = Color(0xFFFFB000);
  static const goldDark = Color(0xFFB87500);
  static const mist = Color(0xFFF3F6FC);
  static const emerald = Color(0xFF00A878);
  static const coral = Color(0xFFF06449);
  static const sky = Color(0xFF1688E8);
  static const violet = Color(0xFF7655D8);

  static ThemeData get light => _create(Brightness.light);
  static ThemeData get dark => _create(Brightness.dark);

  static ThemeData _create(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    const lightInk = Color(0xFF14243A);
    const darkInk = Color(0xFFEAF1FC);
    final scheme = ColorScheme.fromSeed(
      seedColor: navy,
      brightness: brightness,
      primary: isDark ? const Color(0xFF8DBBFF) : navy,
      onPrimary: isDark ? deepNavy : Colors.white,
      secondary: gold,
      onSecondary: const Color(0xFF241600),
      tertiary: isDark ? const Color(0xFF45D6AC) : emerald,
      error: const Color(0xFFE34F58),
      surface: isDark ? const Color(0xFF101F35) : Colors.white,
      onSurface: isDark ? darkInk : lightInk,
      surfaceContainer: isDark ? const Color(0xFF192B45) : const Color(0xFFF0F4FA),
      surfaceContainerLow: isDark ? const Color(0xFF14243B) : const Color(0xFFF7F9FD),
      outline: isDark ? const Color(0xFF425A7B) : const Color(0xFFD5DFEC),
    );
    final base = ThemeData(brightness: brightness, useMaterial3: true);
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark ? const Color(0xFF09172A) : mist,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? const Color(0xFF09172A) : mist,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
      ),
      textTheme: base.textTheme.copyWith(
        headlineLarge: base.textTheme.headlineLarge?.copyWith(
          fontWeight: FontWeight.w900, letterSpacing: -1.25, height: 1.06,
        ),
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w900, letterSpacing: -0.8,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
        titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w900),
      ).apply(
        fontFamily: 'Manrope',
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: isDark ? 0 : 2.5,
        shadowColor: navy.withValues(alpha: isDark ? 0 : 0.09),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.7)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 18),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outline.withValues(alpha: 0.8)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.secondary, width: 2.2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: gold,
          foregroundColor: const Color(0xFF241600),
          elevation: 1,
          shadowColor: gold.withValues(alpha: 0.22),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
          textStyle: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.outline, width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        elevation: 8,
        indicatorColor: gold.withValues(alpha: isDark ? 0.28 : 0.34),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          color: scheme.onSurface,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w900 : FontWeight.w600,
          fontSize: 11,
        )),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        side: BorderSide(color: scheme.outline.withValues(alpha: 0.65)),
        labelStyle: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w800),
      ),
      dividerTheme: DividerThemeData(color: scheme.outline.withValues(alpha: 0.7)),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          color: scheme.onSurface, fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
