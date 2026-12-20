import 'package:material_ui/material_ui.dart';

class EclipseColors {
  EclipseColors._();

  static const Color obsidian = Color(0xFF0B0B0E);
  static const Color surface = Color(0xFF141418);
  static const Color surfaceElevated = Color(0xFF1C1C22);
  static const Color card = Color(0xFF16161C);

  /// Classic Netflix high-contrast ivory white for primary Play actions.
  static const Color playWhite = Color(0xFFF4F4F6);

  /// Refined champagne-amber solar corona accent.
  static const Color coronaAmber = Color(0xFFE5A93C);
  static const Color coronaGold = Color(0xFFF3C36B);
  static const Color coronaDeep = Color(0xFF9C6310);

  static const Color borderSubtle = Color(0x16FFFFFF);
  static const Color borderActive = Color(0x99F3C36B);

  static const Color textPrimary = Color(0xFFF4F4F6);
  static const Color textSecondary = Color(0xFFB3B3BC);
  static const Color textMuted = Color(0xFF767682);

  static const Color danger = Color(0xFFEF4444);
  static const Color success = Color(0xFF22C55E);
}

class EclipseTheme {
  EclipseTheme._();

  static ThemeData build() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: EclipseColors.obsidian,
      canvasColor: EclipseColors.obsidian,
      colorScheme: const ColorScheme.dark(
        primary: EclipseColors.coronaAmber,
        onPrimary: EclipseColors.obsidian,
        secondary: EclipseColors.coronaGold,
        onSecondary: EclipseColors.obsidian,
        surface: EclipseColors.surface,
        onSurface: EclipseColors.textPrimary,
        error: EclipseColors.danger,
        onError: EclipseColors.textPrimary,
      ),
      cardTheme: CardThemeData(
        color: EclipseColors.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(
            color: EclipseColors.borderSubtle,
            width: 1,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: EclipseColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      textTheme: base.textTheme.copyWith(
        displaySmall: const TextStyle(
          color: EclipseColors.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.9,
          height: 1.08,
        ),
        headlineMedium: const TextStyle(
          color: EclipseColors.textPrimary,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
        titleLarge: const TextStyle(
          color: EclipseColors.textPrimary,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        titleMedium: const TextStyle(
          color: EclipseColors.textPrimary,
          fontWeight: FontWeight.w500,
        ),
        bodyMedium: const TextStyle(
          color: EclipseColors.textSecondary,
          height: 1.45,
        ),
        bodySmall: const TextStyle(
          color: EclipseColors.textMuted,
          letterSpacing: 0.15,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: EclipseColors.surfaceElevated,
        hintStyle: const TextStyle(color: EclipseColors.textMuted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: EclipseColors.borderSubtle,
            width: 1,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: EclipseColors.borderSubtle,
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: EclipseColors.coronaGold,
            width: 1,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: EclipseColors.playWhite,
          foregroundColor: EclipseColors.obsidian,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: EclipseColors.textPrimary,
          backgroundColor: const Color(0x38FFFFFF),
          side: const BorderSide(
            color: Color(0x28FFFFFF),
            width: 1,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: EclipseColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(
            color: EclipseColors.borderSubtle,
            width: 1,
          ),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(const Color(0x33FFFFFF)),
        thickness: WidgetStateProperty.all(5),
        radius: const Radius.circular(99),
      ),
    );
  }
}
