import 'package:flutter/material.dart';

/// Palette froide de Zap : marine nuit, bleu électrique, cyan glacé, argent, rouge en touche.
class ZapColors {
  static const night = Color(0xFF070B1A);
  static const card = Color(0xFF121A33);
  static const line = Color(0xFF1A2440);
  static const blue = Color(0xFF2F6BFF);
  static const cyan = Color(0xFF3DE8FF);
  static const silver = Color(0xFFC9D3E3);
  static const ice = Color(0xFFF2F7FF);
  static const red = Color(0xFFFF3355);
  static const muted = Color(0xFF7F8CAE);
}

ThemeData zapTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: ZapColors.night,
    colorScheme: const ColorScheme.dark(
      primary: ZapColors.cyan,
      onPrimary: ZapColors.night,
      secondary: ZapColors.blue,
      surface: ZapColors.card,
      onSurface: ZapColors.ice,
      error: ZapColors.red,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ZapColors.night,
      foregroundColor: ZapColors.ice,
      elevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: ZapColors.night,
      indicatorColor: ZapColors.card,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? ZapColors.cyan : ZapColors.silver,
        ),
      ),
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 11, color: ZapColors.silver),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ZapColors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
  );
}
