import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_card.dart';
import 'app_skeleton.dart';

/// A compact summary figure: icon, number (counts up when it first appears or changes), label.
class AppStatCard extends StatelessWidget {
  const AppStatCard({super.key, required this.label, required this.value, required this.icon, this.tone = AppStatTone.primary, this.isLoading = false});

  final String label;
  final int? value;
  final IconData icon;
  final AppStatTone tone;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      AppStatTone.primary => (AppColors.primarySoft, AppColors.primary),
      AppStatTone.success => (AppColors.successSoft, AppColors.successText),
      AppStatTone.neutral => (AppColors.inactiveBackground, AppColors.inactiveForeground),
    };
    return AppCard(
      flat: true,
      padding: const EdgeInsets.all(AppSpacing.lg),
      semanticLabel: isLoading || value == null ? '$label: loading' : '$label: $value',
      child: ExcludeSemantics(
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: bg, borderRadius: AppRadius.mdAll),
            child: Icon(icon, size: 20, color: fg),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (isLoading || value == null)
                const Padding(padding: EdgeInsets.symmetric(vertical: 5), child: AppShimmerScope(child: AppSkeleton(width: 44, height: 20)))
              else
                TweenAnimationBuilder<int>(
                  tween: IntTween(begin: 0, end: value!),
                  duration: AppAnimations.of(context, AppAnimations.entrance),
                  curve: AppAnimations.emphasized,
                  builder: (context, v, _) => Text('$v', style: AppTypography.stat),
                ),
              Text(label, style: AppTypography.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
      ),
    );
  }
}

enum AppStatTone { primary, success, neutral }
