import 'package:flutter/material.dart';

import '../../../../core/theme/status_colors.dart';
import '../../domain/entities/employee.dart';
import 'long_service_badge.dart';
import 'status_chip.dart';

/// One employee in the compact/medium list. Highlighted (server-decided) → green tint, 4 dp
/// green leading border and the badge (FF-04, AC-40). Inactive → chip (FF-05, AC-41).
class EmployeeCard extends StatelessWidget {
  const EmployeeCard({super.key, required this.employee, this.onTap});

  final Employee employee;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.statusColors;
    final theme = Theme.of(context);
    final highlighted = employee.isHighlighted;

    return Card(
      key: ValueKey('employee-card-${employee.id}'),
      clipBehavior: Clip.antiAlias,
      color: highlighted ? colors.highlightBackground : null,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: highlighted ? BoxDecoration(border: Border(left: BorderSide(color: colors.highlightBorder, width: 4))) : null,
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(employee.fullName,
                    style: theme.textTheme.titleMedium?.copyWith(color: highlighted ? colors.highlightOnBackground : null),
                    overflow: TextOverflow.ellipsis),
              ),
              Text(employee.employeeCode, style: theme.textTheme.labelMedium),
            ]),
            const SizedBox(height: 4),
            Text('${employee.designation} · ${employee.department.name}', style: theme.textTheme.bodyMedium, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(employee.email, style: theme.textTheme.bodySmall, overflow: TextOverflow.ellipsis),
            if (highlighted || !employee.isActive) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                if (highlighted) const LongServiceBadge(),
                if (!employee.isActive) const InactiveChip(),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}
