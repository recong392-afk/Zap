import 'package:flutter/material.dart';

/// Palette de Zap : fond graphite très sombre, accent orange braise, rouge pour les alertes.
/// Les noms (cyan, blue…) viennent de l'ancienne palette froide : seules les valeurs ont changé.
class ZapColors {
  static const night = Color(0xFF0B0F14); // fond des écrans
  static const card = Color(0xFF161D24); // cartes, champs, bulles reçues
  static const line = Color(0xFF222C35);
  static const blue = Color(0xFF7A2F1C); // bulles envoyées, pastilles
  static const cyan = Color(0xFFFF6A3D); // accent : boutons, onglet actif, badges
  static const silver = Color(0xFFC8CFD6);
  static const ice = Color(0xFFF1F4F7);
  static const red = Color(0xFFFF3B5C);
  static const muted = Color(0xFF8696A0);
  static const pill = Color(0xFF3A1B12); // pastille de l'onglet sélectionné
  static const accent = cyan;
}

const zapTextShadow = [Shadow(blurRadius: 6, color: Colors.black54)];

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
      indicatorColor: ZapColors.pill,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? ZapColors.cyan : ZapColors.silver,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? ZapColors.ice : ZapColors.silver,
          shadows: zapTextShadow,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ZapColors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide.none,
      ),
    ),
  );
}
