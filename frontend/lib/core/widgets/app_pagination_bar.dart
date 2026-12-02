import 'package:flutter/material.dart';

import '../pagination/page.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_button.dart';

/// "Showing 11–20 of 34 departments" with Previous / Next and a "Page 2 of 4" indicator. The
/// range and page numbers come from the API's pagination meta; nothing is computed beyond display.
class AppPaginationBar extends StatelessWidget {
  const AppPaginationBar({super.key, required this.meta, required this.itemsOnPage, required this.noun, required this.onPageChanged, this.busy = false});

  final PageMeta meta;
  final int itemsOnPage;

  /// Plural noun for the summary, e.g. "departments".
  final String noun;
  final ValueChanged<int> onPageChanged;

  /// A page load is in flight: both buttons are disabled so pages cannot be skipped by double taps.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final from = itemsOnPage == 0 ? 0 : (meta.currentPage - 1) * meta.perPage + 1;
    final to = itemsOnPage == 0 ? 0 : from + itemsOnPage - 1;
    final canPrevious = meta.currentPage > 1 && !busy;
    final canNext = meta.hasMore && !busy;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: AppSpacing.sm,
        spacing: AppSpacing.lg,
        children: [
          Text('Showing $from–$to of ${meta.total} $noun', style: AppTypography.caption),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: AppSpacing.sm, children: [
            AppButton(key: const Key('page-previous'), label: 'Previous', icon: Icons.chevron_left_rounded, variant: AppButtonVariant.secondary, compact: true, onPressed: canPrevious ? () => onPageChanged(meta.currentPage - 1) : null),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Text('Page ${meta.currentPage} of ${meta.lastPage < 1 ? 1 : meta.lastPage}', style: AppTypography.bodyStrong),
            ),
            AppButton(key: const Key('page-next'), label: 'Next', icon: Icons.chevron_right_rounded, variant: AppButtonVariant.secondary, compact: true, onPressed: canNext ? () => onPageChanged(meta.currentPage + 1) : null),
          ]),
        ],
      ),
    );
  }
}
