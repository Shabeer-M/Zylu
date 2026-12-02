import 'package:flutter/material.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/theme/app_animations.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';

/// Pagination states (FF-03, FF-12): loading more, a load-more error with retry, an explicit
/// "Load more" fallback, or the end of the list.
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({super.key, required this.isLoading, required this.failure, required this.hasMore, required this.total, required this.onLoadMore});

  final bool isLoading;
  final Failure? failure;
  final bool hasMore;
  final int total;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (isLoading) {
      child = Semantics(liveRegion: true, label: 'Loading more employees', child: const SizedBox(key: ValueKey('loading'), height: 28, width: 28, child: CircularProgressIndicator(strokeWidth: 3)));
    } else if (failure != null) {
      child = Column(key: const ValueKey('error'), mainAxisSize: MainAxisSize.min, children: [
        Text(failure!.message, textAlign: TextAlign.center, style: AppTypography.secondary),
        const SizedBox(height: AppSpacing.sm),
        AppButton(label: 'Retry', icon: Icons.refresh_rounded, variant: AppButtonVariant.secondary, compact: true, onPressed: onLoadMore),
      ]);
    } else if (hasMore) {
      child = AppButton(key: const Key('load-more'), label: 'Load more', variant: AppButtonVariant.secondary, onPressed: onLoadMore);
    } else {
      child = Text('$total employee${total == 1 ? '' : 's'}', key: const ValueKey('end'), style: AppTypography.caption);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Center(child: AnimatedSwitcher(duration: AppAnimations.of(context, AppAnimations.base), child: child)),
    );
  }
}
