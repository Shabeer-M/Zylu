import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum AppSnackTone { success, error, info }

/// Short, consistent feedback after an action. Floats at a comfortable width on large screens.
abstract final class AppSnackbar {
  static void show(BuildContext context, String message, {AppSnackTone tone = AppSnackTone.info}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final width = MediaQuery.sizeOf(context).width;
    final (icon, color) = switch (tone) {
      AppSnackTone.success => (Icons.check_circle_rounded, AppColors.highlightIndicator),
      AppSnackTone.error => (Icons.error_rounded, AppColors.errorBorder),
      AppSnackTone.info => (Icons.info_rounded, AppColors.primarySoftBorder),
    };
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        width: width > 520 ? 440 : null,
        margin: width > 520 ? null : const EdgeInsets.all(AppSpacing.lg),
        duration: AppAnimations.snackbar,
        content: Row(children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(message, style: AppTypography.body.copyWith(color: AppColors.textOnPrimary))),
        ]),
      ));
  }
}
