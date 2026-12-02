import 'package:flutter/material.dart';

import '../../../departments/domain/entities/department.dart';
import '../../domain/entities/employee_query.dart';
import '../../domain/entities/employment_status.dart';

/// FF-07: status, department (complete list), highlighted only and sort. Combined with search.
class EmployeeFilters extends StatelessWidget {
  const EmployeeFilters({
    super.key,
    required this.query,
    required this.departments,
    required this.departmentsLoading,
    required this.onChanged,
    required this.onCleared,
  });

  final EmployeeQuery query;
  final List<Department> departments;
  final bool departmentsLoading;
  final void Function({required EmploymentStatus? status, required int? departmentId, required bool highlightedOnly, required EmployeeSort sort}) onChanged;
  final VoidCallback onCleared;

  void _emit({EmploymentStatus? Function()? status, int? Function()? departmentId, bool? highlightedOnly, EmployeeSort? sort}) => onChanged(
        status: status != null ? status() : query.status,
        departmentId: departmentId != null ? departmentId() : query.departmentId,
        highlightedOnly: highlightedOnly ?? query.highlightedOnly,
        sort: sort ?? query.sort,
      );

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 170,
            child: DropdownButtonFormField<EmploymentStatus?>(
              key: const Key('filter-status'),
              initialValue: query.status,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Status', isDense: true),
              items: [
                const DropdownMenuItem(value: null, child: Text('All statuses')),
                for (final status in EmploymentStatus.values) DropdownMenuItem(value: status, child: Text(status.label)),
              ],
              onChanged: (value) => _emit(status: () => value),
            ),
          ),
          SizedBox(
            width: 220,
            child: DropdownButtonFormField<int?>(
              key: ValueKey('filter-department-${departments.length}'),
              initialValue: departments.any((d) => d.id == query.departmentId) ? query.departmentId : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: departmentsLoading ? 'Department (loading…)' : 'Department', isDense: true),
              items: [
                const DropdownMenuItem(value: null, child: Text('All departments')),
                for (final department in departments) DropdownMenuItem(value: department.id, child: Text(department.name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: departmentsLoading ? null : (value) => _emit(departmentId: () => value),
            ),
          ),
          SizedBox(
            width: 190,
            child: DropdownButtonFormField<EmployeeSort>(
              key: const Key('filter-sort'),
              initialValue: query.sort,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Sort', isDense: true),
              items: [for (final sort in EmployeeSort.values) DropdownMenuItem(value: sort, child: Text(sort.label))],
              onChanged: (value) => _emit(sort: value),
            ),
          ),
          FilterChip(
            key: const Key('filter-highlighted'),
            avatar: const Icon(Icons.workspace_premium, size: 18),
            label: const Text('More than 5 years'),
            selected: query.highlightedOnly,
            onSelected: (selected) => _emit(highlightedOnly: selected),
          ),
          if (query.hasFilters)
            TextButton.icon(key: const Key('filter-clear'), onPressed: onCleared, icon: const Icon(Icons.clear), label: const Text('Clear filters')),
        ],
      );
}
