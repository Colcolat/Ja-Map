import 'package:flutter/material.dart';

/// Controlador global simple para alternar entre Modo Oscuro (Night Koi)
/// y Modo Claro (Día en el Estanque) desde el AppBar.
class ThemeController {
  ThemeController._();

  static final ValueNotifier<bool> isLightMode = ValueNotifier<bool>(false);

  static bool get isLight => isLightMode.value;

  static void toggle() {
    isLightMode.value = !isLightMode.value;
  }

  static void setLight(bool value) {
    isLightMode.value = value;
  }
}
