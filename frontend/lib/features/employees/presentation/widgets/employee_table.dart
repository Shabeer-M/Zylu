import 'package:flutter/material.dart';

import '../../../../core/theme/status_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../domain/entities/employee.dart';
import 'long_service_badge.dart';
import 'status_chip.dart';

/// Expanded layout (≥ 1024 dp): a table with the same highlight treatment as the cards.
class EmployeeTable extends StatelessWidget {
  const EmployeeTable({super.key, required this.employees, required this.onTap});

  final List<Employee> employees;
  final ValueChanged<Employee> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.statusColors;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Container(
          color: theme.colorScheme.surfaceContainerHighest,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: DefaultTextStyle(
            style: theme.textTheme.labelLarge!,
            child: const Row(children: [
              Expanded(flex: 3, child: Text('Name')),
              Expanded(flex: 2, child: Text('Code')),
              Expanded(flex: 3, child: Text('Designation')),
              Expanded(flex: 2, child: Text('Department')),
              Expanded(flex: 2, child: Text('Joined')),
              Expanded(flex: 3, child: Text('Status')),
            ]),
          ),
        ),
        for (final employee in employees)
          InkWell(
            key: ValueKey('employee-row-${employee.id}'),
            onTap: () => onTap(employee),
            child: Container(
              decoration: BoxDecoration(
                color: employee.isHighlighted ? colors.highlightBackground : null,
                border: Border(
                  left: BorderSide(color: employee.isHighlighted ? colors.highlightBorder : Colors.transparent, width: 4),
                  bottom: BorderSide(color: theme.dividerColor.withValues(alpha: 0.3)),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(children: [
                Expanded(flex: 3, child: Text(employee.fullName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
                Expanded(flex: 2, child: Text(employee.employeeCode, overflow: TextOverflow.ellipsis)),
                Expanded(flex: 3, child: Text(employee.designation, overflow: TextOverflow.ellipsis)),
                Expanded(flex: 2, child: Text(employee.department.name, overflow: TextOverflow.ellipsis)),
                Expanded(flex: 2, child: Text(DateDisplay.long(employee.joiningDate))),
                Expanded(
                  flex: 3,
                  child: Wrap(spacing: 6, runSpacing: 4, children: [
                    if (employee.isHighlighted) const LongServiceBadge(),
                    if (!employee.isActive) const InactiveChip(),
                    if (employee.isActive && !employee.isHighlighted) const Text('Active'),
                  ]),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}
