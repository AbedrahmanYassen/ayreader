import 'package:flutter/material.dart';

const navy = Color(0xFF020B26);
const blue = Color(0xFF4A9DFF);

final ThemeData ayReaderTheme = ThemeData(
  useMaterial3: true,
  colorScheme:
      ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.dark)
          .copyWith(surface: navy),
  inputDecorationTheme: const InputDecorationTheme(
    filled: true,
    border: OutlineInputBorder(borderSide: BorderSide.none),
  ),
);

const readerThemes = {
  'Day': (Colors.white, Color(0xFF1A1A1A)),
  'Night': (navy, Color(0xFFD5DEF2)),
  'Sepia': (Color(0xFFF4ECD8), Color(0xFF4B3A26)),
  'Console': (Colors.black, Color(0xFF5CFF7A)),
};
