import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// A calm full-area loading indicator. It fades in after a short delay, so quick loads never
/// flash a spinner.
class AppLoadingState extends StatelessWidget {
  const AppLoadingState({super.key, this.message = 'Loading…'});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Semantics(
          liveRegion: true,
          label: message,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: AppAnimations.of(context, AppAnimations.slow),
            curve: Interval(0.35, 1, curve: AppAnimations.standard),
            builder: (context, v, child) => Opacity(opacity: v, child: child),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
              const SizedBox(height: AppSpacing.md),
              ExcludeSemantics(child: Text(message, style: AppTypography.secondary)),
            ]),
          ),
        ),
      );
}
