import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../employees/domain/entities/employee.dart';
import '../../../employees/presentation/widgets/employee_avatar.dart';
import '../../../employees/presentation/widgets/long_service_badge.dart';
import '../../../employees/presentation/widgets/status_chip.dart';

/// "Recently joined": the newest employees as the API served them, with a way to open each one.
/// Highlighting and years of service are displayed as served (BR-8).
class RecentEmployeesPanel extends StatelessWidget {
  const RecentEmployeesPanel({super.key, required this.employees, required this.isLoading, required this.onOpen, required this.onViewAll, required this.onAdd});

  final List<Employee>? employees;
  final bool isLoading;
  final ValueChanged<Employee> onOpen;
  final VoidCallback onViewAll;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final rows = employees;
    return AppCard(
      flat: true,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: AppSectionHeader(
            icon: Icons.person_add_alt_1_rounded,
            title: 'Recently joined',
            description: 'The newest members of the team.',
            trailing: AppButton(key: const Key('dashboard-view-all'), label: 'View all', variant: AppButtonVariant.ghost, compact: true, onPressed: onViewAll),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (isLoading && rows == null)
          const AppShimmerScope(child: _SkeletonRows())
        else if (rows == null || rows.isEmpty)
          AppEmptyState(compact: true, kind: EmptyStateKind.noEmployees, actionLabel: 'Add employee', actionIcon: Icons.person_add_alt_1_rounded, onAction: onAdd)
        else
          for (final employee in rows) _Row(key: ValueKey('recent-${employee.id}'), employee: employee, onTap: () => onOpen(employee)),
      ]),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.employee, required this.onTap});

  final Employee employee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '${employee.fullName}, ${employee.designation}, ${employee.department.name}, joined ${DateDisplay.long(employee.joiningDate)}',
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          hoverColor: AppColors.surfaceHover,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Row(children: [
              EmployeeAvatar(employee: employee, size: 40, hero: false),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(employee.fullName, style: AppTypography.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('${employee.designation} · ${employee.department.name}', style: AppTypography.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              const SizedBox(width: AppSpacing.md),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(DateDisplay.long(employee.joiningDate), style: AppTypography.caption),
                const SizedBox(height: AppSpacing.xs),
                Wrap(spacing: AppSpacing.xs, children: [
                  if (employee.isHighlighted) const LongServiceBadge(),
                  if (employee.isActive) const ActiveChip() else const InactiveChip(),
                ]),
              ]),
            ]),
          ),
        ),
      );
}

class _SkeletonRows extends StatelessWidget {
  const _SkeletonRows();

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < 4; i++)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Row(children: [
              AppSkeleton(width: 40, height: 40, circle: true),
              SizedBox(width: AppSpacing.md),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [AppSkeleton(width: 140, height: 14), SizedBox(height: AppSpacing.sm), AppSkeleton(width: 200, height: 12)])),
            ]),
          ),
      ]);
}
