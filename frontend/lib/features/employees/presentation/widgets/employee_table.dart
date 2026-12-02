import 'package:flutter/material.dart';

import '../../../../core/theme/app_animations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../domain/entities/employee.dart';
import 'employee_avatar.dart';
import 'long_service_badge.dart';
import 'status_chip.dart';

/// Column proportions shared by the header, rows and skeleton so they always line up.
abstract final class EmployeeTableColumns {
  static const int employee = 5;
  static const int code = 2;
  static const int designation = 3;
  static const int department = 3;
  static const int joined = 2;
  static const int status = 4;
  static const double chevron = 28;
  static const EdgeInsets rowPadding = EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.lg, AppSpacing.md);
}

/// The table's column captions (expanded layout).
class EmployeeTableHeader extends StatelessWidget {
  const EmployeeTableHeader({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: EmployeeTableColumns.rowPadding.copyWith(top: AppSpacing.md, bottom: AppSpacing.md),
        decoration: const BoxDecoration(
          color: AppColors.surfaceMuted,
          border: Border.fromBorderSide(BorderSide(color: AppColors.border)),
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
        ),
        child: DefaultTextStyle(
          style: AppTypography.overline,
          child: const Row(children: [
            Expanded(flex: EmployeeTableColumns.employee, child: Text('EMPLOYEE')),
            Expanded(flex: EmployeeTableColumns.code, child: Text('CODE')),
            Expanded(flex: EmployeeTableColumns.designation, child: Text('DESIGNATION')),
            Expanded(flex: EmployeeTableColumns.department, child: Text('DEPARTMENT')),
            Expanded(flex: EmployeeTableColumns.joined, child: Text('JOINED')),
            Expanded(flex: EmployeeTableColumns.status, child: Text('STATUS')),
            SizedBox(width: EmployeeTableColumns.chevron),
          ]),
        ),
      );
}

/// One employee as a table row (desktop and web). Hover and keyboard focus are visible, and a
/// highlighted employee gets the same light green tint and indicator bar as the cards.
class EmployeeTableRow extends StatefulWidget {
  const EmployeeTableRow({super.key, required this.employee, this.onTap});

  final Employee employee;
  final VoidCallback? onTap;

  @override
  State<EmployeeTableRow> createState() => _EmployeeTableRowState();
}

class _EmployeeTableRowState extends State<EmployeeTableRow> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.employee;
    final colors = context.statusColors;
    final highlighted = e.isHighlighted;
    final bg = highlighted ? (_hovered ? colors.highlightHover : colors.highlightBackground) : (_hovered ? AppColors.surfaceMuted : AppColors.surface);

    return Material(
      key: ValueKey('employee-row-${e.id}'),
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onTap,
        onHover: (v) => setState(() => _hovered = v),
        onFocusChange: (v) => setState(() => _focused = v),
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        child: AnimatedContainer(
          duration: AppAnimations.of(context, AppAnimations.fast),
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              left: const BorderSide(color: AppColors.border),
              right: const BorderSide(color: AppColors.border),
              bottom: BorderSide(color: _focused ? AppColors.primary : AppColors.divider, width: _focused ? 2 : 1),
            ),
          ),
          child: Stack(children: [
            Padding(
              padding: EmployeeTableColumns.rowPadding,
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(
                  flex: EmployeeTableColumns.employee,
                  child: Row(children: [
                    EmployeeAvatar(employee: e, size: 36),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.fullName, style: AppTypography.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(e.email, style: AppTypography.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                  ]),
                ),
                Expanded(flex: EmployeeTableColumns.code, child: Text(e.employeeCode, style: AppTypography.mono, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Expanded(flex: EmployeeTableColumns.designation, child: Text(e.designation, style: AppTypography.body, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Expanded(flex: EmployeeTableColumns.department, child: Text(e.department.name, style: AppTypography.body, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Expanded(
                  flex: EmployeeTableColumns.joined,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(DateDisplay.long(e.joiningDate), style: AppTypography.body, maxLines: 1),
                    Text('${e.yearsOfService} yr${e.yearsOfService == 1 ? '' : 's'} of service', style: AppTypography.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                Expanded(
                  flex: EmployeeTableColumns.status,
                  child: Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.xs, children: [
                    if (highlighted) const LongServiceBadge(),
                    if (e.isActive) const ActiveChip() else const InactiveChip(),
                  ]),
                ),
                const SizedBox(width: EmployeeTableColumns.chevron, child: Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary)),
              ]),
            ),
            if (highlighted) Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: colors.highlightIndicator)),
          ]),
        ),
      ),
    );
  }
}
