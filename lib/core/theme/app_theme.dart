import 'package:flutter/material.dart';

class AppPalette {
  const AppPalette({
    required this.bg,
    required this.sidebar,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
  });

  final Color bg;
  final Color sidebar;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color accentSoft;
  final Color onAccent;

  static const dark = AppPalette(
    bg: Color(0xFF101216),
    sidebar: Color(0xFF15181F),
    surface: Color(0xFF1B1F28),
    surfaceElevated: Color(0xFF232834),
    border: Color(0xFF2A303D),
    textPrimary: Color(0xFFF3EFE8),
    textSecondary: Color(0xFF969CA9),
    accent: Color(0xFFE3A857),
    accentSoft: Color(0x26E3A857),
    onAccent: Color(0xFF1A140B),
  );

  static const light = AppPalette(
    bg: Color(0xFFF7F4EE),
    sidebar: Color(0xFFEFEAE0),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFFAF8F4),
    border: Color(0xFFE2DBD0),
    textPrimary: Color(0xFF1F1C18),
    textSecondary: Color(0xFF6F685F),
    accent: Color(0xFFB86B27),
    accentSoft: Color(0x1FB86B27),
    onAccent: Color(0xFFFFFFFF),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

ThemeData buildAyReaderTheme(Brightness brightness) {
  final p = brightness == Brightness.dark ? AppPalette.dark : AppPalette.light;
  final base = ColorScheme.fromSeed(
    seedColor: p.accent,
    brightness: brightness,
  ).copyWith(
    primary: p.accent,
    onPrimary: p.onAccent,
    surface: p.surface,
    onSurface: p.textPrimary,
    outline: p.border,
    surfaceContainerHighest: p.surfaceElevated,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: base,
    scaffoldBackgroundColor: p.bg,
    dividerColor: p.border,
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: p.border, width: 1),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      foregroundColor: p.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: p.border),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      hintStyle: TextStyle(color: p.textSecondary, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: p.accent, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.textPrimary,
        side: BorderSide(color: p.border),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.surfaceElevated,
      contentTextStyle: TextStyle(color: p.textPrimary),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: p.border),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.border),
      ),
      textStyle: TextStyle(color: p.textPrimary, fontSize: 12),
    ),
  );
}

class ReaderThemeSpec {
  const ReaderThemeSpec({
    required this.name,
    required this.bg,
    required this.fg,
    required this.chromeBg,
    required this.border,
    required this.accent,
    required this.isDark,
  });

  final String name;
  final Color bg;
  final Color fg;
  final Color chromeBg;
  final Color border;
  final Color accent;
  final bool isDark;
}

const Map<String, ReaderThemeSpec> readerThemes = {
  'Paper': ReaderThemeSpec(
    name: 'Paper',
    bg: Color(0xFFFCFBF8),
    fg: Color(0xFF1F1D1A),
    chromeBg: Color(0xFFF3F0E9),
    border: Color(0xFFE3DDD2),
    accent: Color(0xFFB86B27),
    isDark: false,
  ),
  'Sepia': ReaderThemeSpec(
    name: 'Sepia',
    bg: Color(0xFFF3E9D2),
    fg: Color(0xFF423221),
    chromeBg: Color(0xFFEADDC0),
    border: Color(0xFFD6C5A3),
    accent: Color(0xFF9C541A),
    isDark: false,
  ),
  'Slate': ReaderThemeSpec(
    name: 'Slate',
    bg: Color(0xFF1D222B),
    fg: Color(0xFFDCE1EA),
    chromeBg: Color(0xFF151920),
    border: Color(0xFF2D3442),
    accent: Color(0xFF79A8FF),
    isDark: true,
  ),
  'Midnight': ReaderThemeSpec(
    name: 'Midnight',
    bg: Color(0xFF0E1015),
    fg: Color(0xFFE5E0D6),
    chromeBg: Color(0xFF151820),
    border: Color(0xFF262B36),
    accent: Color(0xFFE3A857),
    isDark: true,
  ),
  'Console': ReaderThemeSpec(
    name: 'Console',
    bg: Color(0xFF0A0D0A),
    fg: Color(0xFF66EE7E),
    chromeBg: Color(0xFF101610),
    border: Color(0xFF1E2D1E),
    accent: Color(0xFF66EE7E),
    isDark: true,
  ),
};

ReaderThemeSpec resolveReaderTheme(String? key) {
  if (key == 'Day') return readerThemes['Paper']!;
  if (key == 'Night') return readerThemes['Midnight']!;
  return readerThemes[key] ?? readerThemes['Midnight']!;
}
