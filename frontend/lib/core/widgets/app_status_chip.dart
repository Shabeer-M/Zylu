import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum AppChipTone { success, neutral, primary, warning, danger }

/// A small status pill: coloured text on a soft tint, with an optional icon or status dot.
/// Colour never carries meaning alone: there is always a label.
class AppStatusChip extends StatelessWidget {
  const AppStatusChip({super.key, required this.label, this.tone = AppChipTone.neutral, this.icon, this.showDot = false, this.semanticLabel, this.solid = false, this.background, this.foreground});

  final String label;
  final AppChipTone tone;
  final IconData? icon;
  final bool showDot;
  final String? semanticLabel;

  /// A filled (strong) pill, e.g. the long-service badge.
  final bool solid;

  /// Overrides for semantic status colours coming from the theme.
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final (softBg, fg, strongBg, edge) = switch (tone) {
      AppChipTone.success => (AppColors.successSoft, AppColors.successText, AppColors.successStrong, AppColors.successBorder),
      AppChipTone.primary => (AppColors.primarySoft, AppColors.primaryPressed, AppColors.primary, AppColors.primarySoftBorder),
      AppChipTone.warning => (AppColors.warningSoft, AppColors.warningText, AppColors.warningStrong, AppColors.warningBorder),
      AppChipTone.danger => (AppColors.errorSoft, AppColors.errorText, AppColors.error, AppColors.errorBorder),
      AppChipTone.neutral => (AppColors.inactiveBackground, AppColors.inactiveForeground, AppColors.textSecondary, AppColors.border),
    };
    final bg = background ?? (solid ? strongBg : softBg);
    final color = foreground ?? (solid ? AppColors.textOnPrimary : fg);

    return Semantics(
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: AppAnimations.of(context, AppAnimations.base),
        curve: AppAnimations.standard,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 2, vertical: AppSpacing.xs),
        decoration: BoxDecoration(color: bg, borderRadius: AppRadius.pillAll, border: Border.all(color: solid ? bg : edge)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (showDot) ...[
            Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: AppSpacing.xs + 2),
          ] else if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: AppSpacing.xs),
          ],
          Flexible(child: Text(label, style: AppTypography.chip.copyWith(color: color), overflow: TextOverflow.ellipsis, maxLines: 1)),
        ]),
      ),
    );
  }
}
