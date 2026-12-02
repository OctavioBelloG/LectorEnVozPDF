import 'package:flutter/material.dart';

/// Paleta Bento: fondos neutros + acentos pastel compartidos entre modos.
abstract final class AppColors {
  // Acentos pastel (iguales en claro y oscuro).
  static const lavender = Color(0xFFB8A2F8);
  static const amber = Color(0xFFFFC86B);
  static const sky = Color(0xFFA9D2FF);
  static const pink = Color(0xFFFF9CE3);

  static const accents = [lavender, amber, sky, pink];

  /// Texto sobre tarjetas pastel: siempre oscuro para mantener contraste
  /// (los pastel son claros en ambos modos).
  static const onAccent = Color(0xFF18181B);

  // Modo claro
  static const lightBackground = Color(0xFFF6F6F8);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceAlt = Color(0xFFECECF1);
  static const lightText = Color(0xFF18181B);
  static const lightTextMuted = Color(0xFF6B6B76);

  // Modo oscuro
  static const darkBackground = Color(0xFF121216);
  static const darkSurface = Color(0xFF1E1E24);
  static const darkSurfaceAlt = Color(0xFF2A2A32);
  static const darkText = Color(0xFFF4F4F6);
  static const darkTextMuted = Color(0xFFA1A1AB);

  /// Barra de navegación flotante: píldora oscura en ambos modos.
  static const navPill = Color(0xFF18181B);
  static const navPillDark = Color(0xFF2A2A32);

  static Color accentFor(int index) => accents[index % accents.length];
}
