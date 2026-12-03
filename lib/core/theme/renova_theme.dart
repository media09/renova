import 'package:flutter/material.dart';

abstract final class RenovaTheme {
  static const navy = Color(0xFF10263D);
  static const deepNavy = Color(0xFF0B1A2A);
  static const gold = Color(0xFFFFB51B);
  static const goldDark = Color(0xFFD99000);
  static const mist = Color(0xFFF2F5F8);
  static const emerald = Color(0xFF0C9B78);
  static const coral = Color(0xFFE66B4E);
  static const sky = Color(0xFF3A8DCE);

  static ThemeData get light => _create(Brightness.light);
  static ThemeData get dark => _create(Brightness.dark);

  static ThemeData _create(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: navy,
      brightness: brightness,
      primary: isDark ? const Color(0xFF9FC7EB) : navy,
      onPrimary: isDark ? deepNavy : Colors.white,
      secondary: gold,
      onSecondary: const Color(0xFF302000),
      tertiary: emerald,
      error: const Color(0xFFD94F4F),
      surface: isDark ? const Color(0xFF142337) : Colors.white,
      onSurface: isDark ? const Color(0xFFEAF1F8) : const Color(0xFF17283B),
      surfaceContainer: isDark ? const Color(0xFF1B2D43) : const Color(0xFFF4F7FA),
      outline: isDark ? const Color(0xFF42556B) : const Color(0xFFD6DFE8),
    );
    final base = ThemeData(brightness: brightness, useMaterial3: true);
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark ? const Color(0xFF0C1725) : const Color(0xFFF2F5F8),
      fontFamily: 'Manrope',
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? const Color(0xFF0C1725) : const Color(0xFFF2F5F8),
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.4,
        ),
      ),
      textTheme: base.textTheme.copyWith(
        headlineLarge: base.textTheme.headlineLarge?.copyWith(
          fontWeight: FontWeight.w900, letterSpacing: -1.2, height: 1.08,
        ),
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w850, letterSpacing: -0.7,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w850),
        titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
      ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: isDark ? 0 : 1.5,
        shadowColor: navy.withValues(alpha: isDark ? 0 : 0.07),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.65)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outline.withValues(alpha: 0.75)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.secondary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: gold,
          foregroundColor: const Color(0xFF302000),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          textStyle: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.1),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: gold.withValues(alpha: isDark ? 0.24 : 0.30),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w900 : FontWeight.w600,
          fontSize: 11,
        )),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: scheme.outline.withValues(alpha: 0.6)),
        labelStyle: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w700),
      ),
      dividerTheme: DividerThemeData(color: scheme.outline.withValues(alpha: 0.65)),
    );
  }
}
