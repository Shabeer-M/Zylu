import 'package:flutter/material.dart';

/// The single source of truth for colour. White-first, with one tasteful indigo accent; green,
/// amber and red are reserved for status. No other file should contain a colour literal.
abstract final class AppColors {
  // Surfaces
  static const Color background = Color(0xFFFFFFFF);
  static const Color backgroundSecondary = Color(0xFFF6F7F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF9FAFB);
  static const Color surfaceHover = Color(0xFFF3F4F7);
  static const Color scrim = Color(0x66101828);
  static const Color shadow = Color(0xFF101828);

  // Text (all meet WCAG AA on white)
  static const Color textPrimary = Color(0xFF1B2130);
  static const Color textSecondary = Color(0xFF566071);
  static const Color textTertiary = Color(0xFF6E7687);
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  // Lines
  static const Color border = Color(0xFFE4E7EC);
  static const Color borderStrong = Color(0xFFCDD2DB);
  static const Color divider = Color(0xFFEDEFF3);

  // Accent
  static const Color primary = Color(0xFF4F46E5);
  static const Color primaryHover = Color(0xFF4338CA);
  static const Color primaryPressed = Color(0xFF3730A3);
  static const Color primarySoft = Color(0xFFEEF0FF);
  static const Color primarySoftBorder = Color(0xFFD9DDFB);
  static const Color focusRing = Color(0x404F46E5);

  // Semantic
  static const Color success = Color(0xFF16A34A);
  static const Color successSoft = Color(0xFFEAF7EE);
  static const Color successBorder = Color(0xFFBFE5CB);
  static const Color successText = Color(0xFF166534);
  static const Color successStrong = Color(0xFF15803D);

  static const Color warning = Color(0xFFD97706);
  static const Color warningSoft = Color(0xFFFEF6E0);
  static const Color warningText = Color(0xFF92400E);
  static const Color warningStrong = Color(0xFFB45309);
  static const Color warningBorder = Color(0xFFF4D9A0);

  static const Color error = Color(0xFFDC2626);
  static const Color errorSoft = Color(0xFFFEF2F2);
  static const Color errorBorder = Color(0xFFFBD0D0);
  static const Color errorText = Color(0xFFB42318);

  // Employee status
  static const Color activeBackground = successSoft;
  static const Color activeForeground = successText;
  static const Color inactiveBackground = Color(0xFFF1F3F6);
  static const Color inactiveForeground = textSecondary;
  static const Color inactiveDot = Color(0xFF98A2B3);

  /// "More than five years" (the backend decides who qualifies): a light green row with a clear
  /// green indicator bar.
  static const Color highlightBackground = Color(0xFFF2FAF5);
  static const Color highlightHover = Color(0xFFE8F6EE);
  static const Color highlightIndicator = Color(0xFF22A55B);
  static const Color highlightForeground = successText;

  /// Soft avatar pairs (background, foreground). Green is excluded so it keeps its meaning.
  static const List<(Color, Color)> avatarPalette = [
    (Color(0xFFEEF0FF), Color(0xFF3F3AC4)),
    (Color(0xFFE6F3FD), Color(0xFF0B5CA8)),
    (Color(0xFFE6F6F4), Color(0xFF0F766E)),
    (Color(0xFFFEF3DC), Color(0xFF92400E)),
    (Color(0xFFFDECEF), Color(0xFF9F1239)),
    (Color(0xFFF1EAFE), Color(0xFF5B21B6)),
  ];
}
