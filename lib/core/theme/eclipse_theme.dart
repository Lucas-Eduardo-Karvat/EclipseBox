import 'package:material_ui/material_ui.dart';

class EclipseColors {
  EclipseColors._();

  static const Color obsidian = Color(0xFF09090B);
  static const Color surface = Color(0xFF101014);
  static const Color surfaceElevated = Color(0xFF16161D);
  static const Color card = Color(0xFF17171E);

  static const Color coronaAmber = Color(0xFFF5A623);
  static const Color coronaGold = Color(0xFFFFB84D);
  static const Color coronaDeep = Color(0xFFB86B0A);

  static const Color borderSubtle = Color(0x18FFFFFF);
  static const Color borderActive = Color(0xAAFFB84D);

  static const Color textPrimary = Color(0xFFF4F4F5);
  static const Color textSecondary = Color(0xFFA1A1AA);
  static const Color textMuted = Color(0xFF71717A);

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
          borderRadius: BorderRadius.circular(10),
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
          fontWeight: FontWeight.w600,
          letterSpacing: -0.8,
          height: 1.12,
        ),
        headlineMedium: const TextStyle(
          color: EclipseColors.textPrimary,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
        titleLarge: const TextStyle(
          color: EclipseColors.textPrimary,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.2,
        ),
        titleMedium: const TextStyle(
          color: EclipseColors.textPrimary,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.1,
        ),
        bodyMedium: const TextStyle(
          color: EclipseColors.textSecondary,
          height: 1.45,
        ),
        bodySmall: const TextStyle(
          color: EclipseColors.textMuted,
          letterSpacing: 0.2,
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
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: EclipseColors.borderSubtle,
            width: 1,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: EclipseColors.borderSubtle,
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: EclipseColors.coronaAmber,
            width: 1,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: EclipseColors.coronaAmber,
          foregroundColor: EclipseColors.obsidian,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: EclipseColors.textPrimary,
          side: const BorderSide(
            color: EclipseColors.borderSubtle,
            width: 1,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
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
