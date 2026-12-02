import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Semantic employee-status colours as a theme extension, so widgets say "highlighted" or
/// "inactive", never a hex value. Values come from [AppColors].
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({
    required this.highlightBackground,
    required this.highlightHover,
    required this.highlightIndicator,
    required this.highlightForeground,
    required this.activeBackground,
    required this.activeForeground,
    required this.inactiveBackground,
    required this.inactiveForeground,
    required this.inactiveDot,
  });

  static const standard = StatusColors(
    highlightBackground: AppColors.highlightBackground,
    highlightHover: AppColors.highlightHover,
    highlightIndicator: AppColors.highlightIndicator,
    highlightForeground: AppColors.highlightForeground,
    activeBackground: AppColors.activeBackground,
    activeForeground: AppColors.activeForeground,
    inactiveBackground: AppColors.inactiveBackground,
    inactiveForeground: AppColors.inactiveForeground,
    inactiveDot: AppColors.inactiveDot,
  );

  final Color highlightBackground;
  final Color highlightHover;
  final Color highlightIndicator;
  final Color highlightForeground;
  final Color activeBackground;
  final Color activeForeground;
  final Color inactiveBackground;
  final Color inactiveForeground;
  final Color inactiveDot;

  @override
  StatusColors copyWith({
    Color? highlightBackground,
    Color? highlightHover,
    Color? highlightIndicator,
    Color? highlightForeground,
    Color? activeBackground,
    Color? activeForeground,
    Color? inactiveBackground,
    Color? inactiveForeground,
    Color? inactiveDot,
  }) =>
      StatusColors(
        highlightBackground: highlightBackground ?? this.highlightBackground,
        highlightHover: highlightHover ?? this.highlightHover,
        highlightIndicator: highlightIndicator ?? this.highlightIndicator,
        highlightForeground: highlightForeground ?? this.highlightForeground,
        activeBackground: activeBackground ?? this.activeBackground,
        activeForeground: activeForeground ?? this.activeForeground,
        inactiveBackground: inactiveBackground ?? this.inactiveBackground,
        inactiveForeground: inactiveForeground ?? this.inactiveForeground,
        inactiveDot: inactiveDot ?? this.inactiveDot,
      );

  @override
  StatusColors lerp(ThemeExtension<StatusColors>? other, double t) => other is! StatusColors ? this : (t < 0.5 ? this : other);
}

extension StatusColorsX on BuildContext {
  StatusColors get statusColors => Theme.of(this).extension<StatusColors>() ?? StatusColors.standard;
}
