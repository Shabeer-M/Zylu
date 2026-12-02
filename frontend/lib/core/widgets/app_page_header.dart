import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_section_header.dart';

/// The heading block of a top-level page. On compact screens the title is already in the top bar,
/// so only the description shows; wider layouts show the large title with its [actions].
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({super.key, required this.title, required this.description, required this.compact, this.actions = const []});

  final String title;
  final String description;
  final bool compact;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (compact) return Text(description, style: AppTypography.secondary);
    return AppSectionHeader(
      large: true,
      title: title,
      description: description,
      trailing: actions.isEmpty
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: AppSpacing.md), actions[i]]]),
    );
  }
}
