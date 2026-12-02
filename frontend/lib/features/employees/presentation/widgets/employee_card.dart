import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/entities/employee.dart';
import 'employee_avatar.dart';
import 'long_service_badge.dart';
import 'status_chip.dart';

/// One employee as a card (phones and tablets). A highlighted employee (as decided by the API)
/// gets a light green surface with a clear green indicator bar and the badge; an inactive
/// employee gets the Inactive chip. Hover lifts the card, pressing scales it slightly.
class EmployeeCard extends StatelessWidget {
  const EmployeeCard({super.key, required this.employee, this.onTap, this.fillHeight = false});

  final Employee employee;
  final VoidCallback? onTap;

  /// In a grid the card has a fixed height: pin the chips to the bottom edge so every card lines
  /// up, whether or not its chips wrapped.
  final bool fillHeight;

  /// Height reserved by grid layouts (before text scaling): the identity block plus two chip lines.
  static const double gridExtent = 176;

  @override
  Widget build(BuildContext context) {
    final colors = context.statusColors;
    final highlighted = employee.isHighlighted;

    return AppCard(
      key: ValueKey('employee-card-${employee.id}'),
      onTap: onTap,
      color: highlighted ? colors.highlightBackground : AppColors.surface,
      hoverColor: highlighted ? colors.highlightHover : AppColors.surfaceMuted,
      indicatorColor: highlighted ? colors.highlightIndicator : null,
      padding: const EdgeInsets.fromLTRB(AppSpacing.xl - 2, AppSpacing.lg, AppSpacing.lg, AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: fillHeight ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            EmployeeAvatar(employee: employee),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(employee.fullName, style: AppTypography.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: AppSpacing.sm),
                  Text(employee.employeeCode, style: AppTypography.mono),
                ]),
                const SizedBox(height: 2),
                Text('${employee.designation} · ${employee.department.name}', style: AppTypography.secondary, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(employee.email, style: AppTypography.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
          if (!fillHeight) const SizedBox(height: AppSpacing.md),
          Row(children: [
            Expanded(
              child: Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.xs, children: [
                if (highlighted) const LongServiceBadge(),
                if (employee.isActive) const ActiveChip() else const InactiveChip(),
              ]),
            ),
            const SizedBox(width: AppSpacing.sm),
            const Icon(Icons.timelapse_rounded, size: 14, color: AppColors.textTertiary),
            const SizedBox(width: AppSpacing.xs),
            Text('${employee.yearsOfService} yr${employee.yearsOfService == 1 ? '' : 's'}', style: AppTypography.caption),
          ]),
        ],
      ),
    );
  }
}
