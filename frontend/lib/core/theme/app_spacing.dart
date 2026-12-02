import 'package:flutter/widgets.dart';

import 'breakpoints.dart';

/// Spacing scale and layout constants (4 dp grid).
abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
  static const double huge = 64;

  // Layout
  static const double pageMaxWidth = 1200;
  static const double detailMaxWidth = 960;
  static const double formMaxWidth = 880;
  static const double authCardWidth = 436;
  static const double sidebarWidth = 248;
  static const double railWidth = 88;
  static const double controlHeight = 44;
  static const double touchTarget = 48;
  static const double topBarHeight = 60;

  /// Horizontal page padding for each window size class.
  static double pageGutter(WindowSize size) => switch (size) {
        WindowSize.compact => lg,
        WindowSize.medium => xl,
        WindowSize.expanded => xxl,
      };

  static EdgeInsets pagePadding(WindowSize size) => EdgeInsets.symmetric(horizontal: pageGutter(size), vertical: size == WindowSize.compact ? lg : xl);
}

/// Const gaps, so screens never hard-code `SizedBox(height: 12)`.
abstract final class AppGap {
  static const SizedBox v4 = SizedBox(height: AppSpacing.xs);
  static const SizedBox v8 = SizedBox(height: AppSpacing.sm);
  static const SizedBox v12 = SizedBox(height: AppSpacing.md);
  static const SizedBox v16 = SizedBox(height: AppSpacing.lg);
  static const SizedBox v24 = SizedBox(height: AppSpacing.xl);
  static const SizedBox v32 = SizedBox(height: AppSpacing.xxl);
  static const SizedBox h4 = SizedBox(width: AppSpacing.xs);
  static const SizedBox h8 = SizedBox(width: AppSpacing.sm);
  static const SizedBox h12 = SizedBox(width: AppSpacing.md);
  static const SizedBox h16 = SizedBox(width: AppSpacing.lg);
  static const SizedBox h24 = SizedBox(width: AppSpacing.xl);
}
