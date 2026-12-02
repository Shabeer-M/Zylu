import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Typography scale. Only two weights (regular, medium) plus bold keep the hierarchy calm.
abstract final class AppTypography {
  static const String fontFamily = 'Roboto';
  static const List<String> fontFamilyFallback = ['Inter', 'SF Pro Text', 'Segoe UI', 'Helvetica Neue', 'Arial'];

  static const TextStyle _base = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    color: AppColors.textPrimary,
    height: 1.4,
    letterSpacing: 0,
  );

  static final TextStyle display = _base.copyWith(fontSize: 32, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: -0.6);
  static final TextStyle pageTitle = _base.copyWith(fontSize: 26, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -0.4);
  static final TextStyle sectionTitle = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w700, height: 1.3, letterSpacing: -0.1);
  static final TextStyle cardTitle = _base.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.3, letterSpacing: -0.05);
  static final TextStyle bodyLarge = _base.copyWith(fontSize: 15, height: 1.5);
  static final TextStyle body = _base.copyWith(fontSize: 14, height: 1.5);
  static final TextStyle bodyStrong = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w500, height: 1.5);
  static final TextStyle secondary = _base.copyWith(fontSize: 14, height: 1.5, color: AppColors.textSecondary);
  static final TextStyle caption = _base.copyWith(fontSize: 12.5, height: 1.4, color: AppColors.textSecondary);
  static final TextStyle label = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w500, height: 1.3);
  static final TextStyle overline = _base.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.3, letterSpacing: 0.6, color: AppColors.textSecondary);
  static final TextStyle button = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w500, height: 1.2, letterSpacing: 0.1);
  static final TextStyle chip = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: 0.1);
  static final TextStyle mono = _base.copyWith(fontSize: 12.5, fontWeight: FontWeight.w500, color: AppColors.textSecondary, fontFeatures: const [FontFeature.tabularFigures()]);
  static final TextStyle stat = _base.copyWith(fontSize: 26, fontWeight: FontWeight.w700, height: 1.1, letterSpacing: -0.4, fontFeatures: const [FontFeature.tabularFigures()]);

  /// The Material text theme, mapped from the scale above.
  static TextTheme get textTheme => TextTheme(
        displayLarge: display,
        displayMedium: display,
        displaySmall: pageTitle,
        headlineLarge: pageTitle,
        headlineMedium: pageTitle,
        headlineSmall: sectionTitle,
        titleLarge: sectionTitle,
        titleMedium: cardTitle,
        titleSmall: bodyStrong,
        bodyLarge: bodyLarge,
        bodyMedium: body,
        bodySmall: caption,
        labelLarge: button,
        labelMedium: label,
        labelSmall: overline,
      );
}
