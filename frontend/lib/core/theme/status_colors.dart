import 'package:flutter/material.dart';

/// Colours for long-service highlighting and inactive status (ARCHITECTURE §4.7), WCAG AA.
@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({
    required this.highlightBackground,
    required this.highlightBorder,
    required this.highlightOnBackground,
    required this.inactive,
  });

  static const light = StatusColors(
    highlightBackground: Color(0xFFE6F4EA),
    highlightBorder: Color(0xFF1E8E3E),
    highlightOnBackground: Color(0xFF0D652D),
    inactive: Color(0xFF5F6368),
  );

  static const dark = StatusColors(
    highlightBackground: Color(0xFF0F2E1A),
    highlightBorder: Color(0xFF81C995),
    highlightOnBackground: Color(0xFFCEEAD6),
    inactive: Color(0xFFBDC1C6),
  );

  final Color highlightBackground;
  final Color highlightBorder;
  final Color highlightOnBackground;
  final Color inactive;

  @override
  StatusColors copyWith({Color? highlightBackground, Color? highlightBorder, Color? highlightOnBackground, Color? inactive}) =>
      StatusColors(
        highlightBackground: highlightBackground ?? this.highlightBackground,
        highlightBorder: highlightBorder ?? this.highlightBorder,
        highlightOnBackground: highlightOnBackground ?? this.highlightOnBackground,
        inactive: inactive ?? this.inactive,
      );

  @override
  StatusColors lerp(ThemeExtension<StatusColors>? other, double t) {
    if (other is! StatusColors) return this;
    return StatusColors(
      highlightBackground: Color.lerp(highlightBackground, other.highlightBackground, t)!,
      highlightBorder: Color.lerp(highlightBorder, other.highlightBorder, t)!,
      highlightOnBackground: Color.lerp(highlightOnBackground, other.highlightOnBackground, t)!,
      inactive: Color.lerp(inactive, other.inactive, t)!,
    );
  }
}

extension StatusColorsX on BuildContext {
  StatusColors get statusColors => Theme.of(this).extension<StatusColors>() ?? StatusColors.light;
}
