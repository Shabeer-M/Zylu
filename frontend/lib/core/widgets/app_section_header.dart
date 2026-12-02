import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// A title with an optional description and trailing action, used for page and section headings.
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({super.key, required this.title, this.description, this.trailing, this.large = false, this.icon});

  final String title;
  final String? description;
  final Widget? trailing;

  /// Page-level heading rather than a section heading.
  final bool large;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary), const SizedBox(width: AppSpacing.sm + 2)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text(title, style: large ? AppTypography.pageTitle : AppTypography.sectionTitle)),
                if (description != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(description!, style: AppTypography.secondary),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: AppSpacing.lg), trailing!],
        ],
      );
}
