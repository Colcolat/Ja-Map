import 'package:flutter/material.dart';

/// Paleta adaptable para Ja'Map (Modo Oscuro Night Koi y Modo Claro Dia en el Estanque).
class JaMapPalette {
  final bool isLight;
  final Color surface;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color surfaceOverlay;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color outline;
  final Color outlineSubtle;
  final Color primary;
  final Color aquaAccent;
  final Color koiGold;
  final Color alertOrange;
  final Color infoBlue;
  final Color closedGreen;
  final Color aquaTint;
  final Color goldTint;
  final Color orangeTint;

  const JaMapPalette({
    required this.isLight,
    required this.surface,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.surfaceOverlay,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outline,
    required this.outlineSubtle,
    required this.primary,
    required this.aquaAccent,
    required this.koiGold,
    required this.alertOrange,
    required this.infoBlue,
    required this.closedGreen,
    required this.aquaTint,
    required this.goldTint,
    required this.orangeTint,
  });

  static const JaMapPalette dark = JaMapPalette(
    isLight: false,
    surface: Color(0xFF061010),
    surfaceContainer: Color(0xFF0B1C1C),
    surfaceContainerHigh: Color(0xFF102828),
    surfaceOverlay: Color(0xFF081616),
    onSurface: Color(0xFFE2E8F0),
    onSurfaceVariant: Color(0xFF7FA6A4),
    outline: Color(0xFF234D4B),
    outlineSubtle: Color(0xFF163332),
    primary: Color(0xFF0D9488),
    aquaAccent: Color(0xFF5EEAD4),
    koiGold: Color(0xFFF59E0B),
    alertOrange: Color(0xFFEA580C),
    infoBlue: Color(0xFF0284C7),
    closedGreen: Color(0xFF16A34A),
    aquaTint: Color(0xFF0D2B2A),
    goldTint: Color(0xFF2A1E08),
    orangeTint: Color(0xFF2C1308),
  );

  static const JaMapPalette light = JaMapPalette(
    isLight: true,
    surface: Color(0xFFF1F8F7),
    surfaceContainer: Color(0xFFFFFFFF),
    surfaceContainerHigh: Color(0xFFE6F3F1),
    surfaceOverlay: Color(0xFFFFFFFF),
    onSurface: Color(0xFF0D2625),
    onSurfaceVariant: Color(0xFF4D7270),
    outline: Color(0xFFC5DDD9),
    outlineSubtle: Color(0xFFDFEEEC),
    primary: Color(0xFF0D9488),
    aquaAccent: Color(0xFF0F766E),
    koiGold: Color(0xFFD97706),
    alertOrange: Color(0xFFEA580C),
    infoBlue: Color(0xFF0284C7),
    closedGreen: Color(0xFF15803D),
    aquaTint: Color(0xFFCCFBF1),
    goldTint: Color(0xFFFEF3C7),
    orangeTint: Color(0xFFFFEDD5),
  );

  static JaMapPalette current(bool isLight) => isLight ? light : dark;
}

/// Tokens estaticos base del sistema "Ja'Map — Night Koi Hydro-Tech".
class JaMapTokens {
  JaMapTokens._();

  static const Color surface = Color(0xFF061010);
  static const Color surfaceContainer = Color(0xFF0B1C1C);
  static const Color surfaceContainerHigh = Color(0xFF102828);
  static const Color surfaceOverlay = Color(0xFF081616);

  static const Color onSurface = Color(0xFFE2E8F0);
  static const Color onSurfaceVariant = Color(0xFF7FA6A4);

  static const Color outline = Color(0xFF234D4B);
  static const Color outlineSubtle = Color(0xFF163332);

  static const Color primary = Color(0xFF0D9488);
  static const Color onPrimary = Color(0xFF041211);
  static const Color aquaAccent = Color(0xFF5EEAD4);
  static const Color koiGold = Color(0xFFF59E0B);
  static const Color alertOrange = Color(0xFFEA580C);
  static const Color infoBlue = Color(0xFF0284C7);
  static const Color closedGreen = Color(0xFF16A34A);

  static const Color aquaTint = Color(0xFF0D2B2A);
  static const Color goldTint = Color(0xFF2A1E08);
  static const Color orangeTint = Color(0xFF2C1308);
}
