import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_button.dart';
import 'app_illustration.dart';

enum EmptyStateKind { noEmployees, noSearchResults, noFilterMatches, noDepartments, offline, noData, error }

/// An intentional, polished empty state: illustration, a clear heading, one helpful sentence and
/// the relevant action. Text defaults depend on [kind] and can be overridden.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    this.kind = EmptyStateKind.noData,
    this.title,
    this.description,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
    this.action,
    this.compact = false,
  });

  final EmptyStateKind kind;
  final String? title;
  final String? description;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  /// A fully custom action widget, used instead of [actionLabel].
  final Widget? action;

  /// Smaller illustration and spacing, for use inside cards.
  final bool compact;

  (IconData, IconData?, IllustrationTone, String, String) get _defaults => switch (kind) {
        EmptyStateKind.noEmployees => (Icons.groups_2_outlined, Icons.add_rounded, IllustrationTone.primary, 'No employees yet', 'Add your first employee to start building your directory.'),
        EmptyStateKind.noSearchResults => (Icons.search_rounded, Icons.question_mark_rounded, IllustrationTone.primary, 'No results found', 'We couldn’t find anyone matching your search. Try a different name, email or employee code.'),
        EmptyStateKind.noFilterMatches => (Icons.filter_alt_outlined, Icons.close_rounded, IllustrationTone.primary, 'No employees match your filters', 'Try removing a filter or two to see more people.'),
        EmptyStateKind.noDepartments => (Icons.apartment_rounded, Icons.add_rounded, IllustrationTone.primary, 'No departments available', 'Departments will appear here once they have been created.'),
        EmptyStateKind.offline => (Icons.wifi_off_rounded, Icons.sync_problem_rounded, IllustrationTone.warning, 'No internet connection', 'Check your connection, then try again.'),
        EmptyStateKind.noData => (Icons.inbox_outlined, null, IllustrationTone.primary, 'Nothing to show yet', 'There is no data available right now.'),
        EmptyStateKind.error => (Icons.cloud_off_rounded, Icons.priority_high_rounded, IllustrationTone.danger, 'Something went wrong', 'We couldn’t complete that. Please try again.'),
      };

  @override
  Widget build(BuildContext context) {
    final (icon, accent, tone, defaultTitle, defaultDescription) = _defaults;
    final shownDescription = description ?? defaultDescription;
    final primaryAction = action ??
        (actionLabel == null
            ? null
            : AppButton(label: actionLabel!, icon: actionIcon, onPressed: onAction));

    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: compact ? AppSpacing.lg : AppSpacing.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Semantics(
            container: true,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AppIllustration(icon: icon, accentIcon: accent, tone: tone, size: compact ? 132 : 176),
              SizedBox(height: compact ? AppSpacing.md : AppSpacing.lg),
              Semantics(header: true, child: Text(title ?? defaultTitle, textAlign: TextAlign.center, style: AppTypography.sectionTitle)),
              if (shownDescription.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(shownDescription, textAlign: TextAlign.center, style: AppTypography.secondary),
              ],
              if (primaryAction != null || secondaryLabel != null) ...[
                SizedBox(height: compact ? AppSpacing.lg : AppSpacing.xl),
                Wrap(alignment: WrapAlignment.center, spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
                  ?primaryAction,
                  if (secondaryLabel != null) AppButton(label: secondaryLabel!, variant: AppButtonVariant.ghost, onPressed: onSecondary),
                ]),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
