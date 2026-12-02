import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum AppBannerTone { info, error, success, warning }

/// An inline message (form errors, "session expired"). It fades and expands in; it never
/// relies on colour alone: there is always an icon and text.
class AppBanner extends StatelessWidget {
  const AppBanner({super.key, required this.message, this.tone = AppBannerTone.info});

  final String message;
  final AppBannerTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg, icon) = switch (tone) {
      AppBannerTone.error => (AppColors.errorSoft, AppColors.errorBorder, AppColors.errorText, Icons.error_outline_rounded),
      AppBannerTone.success => (AppColors.successSoft, AppColors.successBorder, AppColors.successText, Icons.check_circle_outline_rounded),
      AppBannerTone.warning => (AppColors.warningSoft, AppColors.warningBorder, AppColors.warningText, Icons.warning_amber_rounded),
      AppBannerTone.info => (AppColors.primarySoft, AppColors.primarySoftBorder, AppColors.primaryPressed, Icons.info_outline_rounded),
    };
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppAnimations.of(context, AppAnimations.base),
      curve: AppAnimations.standard,
      builder: (context, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * -6), child: child)),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md + 2),
          decoration: BoxDecoration(color: bg, borderRadius: AppRadius.mdAll, border: Border.all(color: border)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Text(message, style: AppTypography.body.copyWith(color: fg))),
          ]),
        ),
      ),
    );
  }
}
