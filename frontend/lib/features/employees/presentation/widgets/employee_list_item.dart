import 'package:flutter/material.dart';

import '../../../../core/theme/breakpoints.dart';
import '../../domain/entities/employee.dart';
import 'employee_card.dart';
import 'employee_table.dart';

/// One directory entry in whichever form the layout asks for: a card (list, grid) or a table
/// row. A single widget, so the list never has two diverging implementations.
class EmployeeListItem extends StatelessWidget {
  const EmployeeListItem({super.key, required this.employee, required this.layout, this.onTap});

  final Employee employee;
  final ContentLayout layout;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => layout == ContentLayout.table ? EmployeeTableRow(employee: employee, onTap: onTap) : EmployeeCard(employee: employee, onTap: onTap, fillHeight: layout == ContentLayout.grid);
}
