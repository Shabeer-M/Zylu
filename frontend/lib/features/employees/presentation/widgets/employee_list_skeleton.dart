import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/widgets/app_skeleton.dart';
import 'employee_table.dart';

/// Loading placeholders shaped like the real rows, so content does not jump when it arrives.
class EmployeeListSkeleton extends StatelessWidget {
  const EmployeeListSkeleton({super.key, required this.layout, this.count = 6});

  final ContentLayout layout;
  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        label: 'Loading employees',
        excludeSemantics: true,
        child: AppShimmerScope(
          child: switch (layout) {
            ContentLayout.table => _table(),
            ContentLayout.grid => _grid(),
            ContentLayout.list => Column(children: [for (var i = 0; i < count; i++) Padding(padding: const EdgeInsets.only(bottom: AppSpacing.md), child: const _CardSkeleton())]),
          },
        ),
      );

  Widget _grid() => Column(children: [
        for (var i = 0; i < (count / 2).ceil(); i++)
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.md),
            child: Row(children: [Expanded(child: _CardSkeleton()), SizedBox(width: AppSpacing.md), Expanded(child: _CardSkeleton())]),
          ),
      ]);

  Widget _table() => Column(children: [
        const EmployeeTableHeader(),
        for (var i = 0; i < count; i++) const _RowSkeleton(),
        Container(
          height: AppSpacing.lg,
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(left: BorderSide(color: AppColors.border), right: BorderSide(color: AppColors.border), bottom: BorderSide(color: AppColors.border)),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.lg)),
          ),
        ),
      ]);
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.lgAll, border: Border.all(color: AppColors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const AppSkeleton(circle: true, height: 44),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const AppSkeleton(width: 150, height: 15),
              const SizedBox(height: AppSpacing.sm),
              const AppSkeleton(width: 190, height: 12),
              const SizedBox(height: AppSpacing.xs + 2),
              const AppSkeleton(width: 120, height: 10),
            ])),
          ]),
          const SizedBox(height: AppSpacing.md),
          const Row(children: [AppSkeleton(width: 70, height: 22, radius: AppRadius.pill), SizedBox(width: AppSpacing.sm), AppSkeleton(width: 54, height: 22, radius: AppRadius.pill)]),
        ]),
      );
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton();

  @override
  Widget build(BuildContext context) => Container(
        padding: EmployeeTableColumns.rowPadding,
        decoration: const BoxDecoration(color: AppColors.surface, border: Border(left: BorderSide(color: AppColors.border), right: BorderSide(color: AppColors.border), bottom: BorderSide(color: AppColors.divider))),
        child: const Row(children: [
          Expanded(flex: EmployeeTableColumns.employee, child: Row(children: [AppSkeleton(circle: true, height: 36), SizedBox(width: AppSpacing.md), AppSkeleton(width: 140, height: 14)])),
          Expanded(flex: EmployeeTableColumns.code, child: AppSkeleton(width: 60, height: 12)),
          Expanded(flex: EmployeeTableColumns.designation, child: AppSkeleton(width: 100, height: 12)),
          Expanded(flex: EmployeeTableColumns.department, child: AppSkeleton(width: 80, height: 12)),
          Expanded(flex: EmployeeTableColumns.joined, child: AppSkeleton(width: 70, height: 12)),
          Expanded(flex: EmployeeTableColumns.status, child: Align(alignment: Alignment.centerLeft, child: AppSkeleton(width: 90, height: 22, radius: AppRadius.pill))),
          SizedBox(width: EmployeeTableColumns.chevron),
        ]),
      );
}
