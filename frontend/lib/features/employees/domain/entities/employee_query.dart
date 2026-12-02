import 'package:equatable/equatable.dart';

import 'employment_status.dart';

/// The API sort whitelist (API_SPECIFICATION §5.2).
enum EmployeeSort {
  name('name', 'Name (A–Z)'),
  nameDesc('-name', 'Name (Z–A)'),
  joiningDateDesc('-joining_date', 'Newest joiners'),
  joiningDate('joining_date', 'Longest serving'),
  employeeCode('employee_code', 'Employee code');

  const EmployeeSort(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

class EmployeeQuery extends Equatable {
  const EmployeeQuery({this.search = '', this.status, this.departmentId, this.highlightedOnly = false, this.sort = EmployeeSort.name});

  final String search;
  final EmploymentStatus? status;
  final int? departmentId;
  final bool highlightedOnly;
  final EmployeeSort sort;

  bool get hasFilters => search.trim().isNotEmpty || status != null || departmentId != null || highlightedOnly;

  EmployeeQuery copyWith({String? search, EmploymentStatus? Function()? status, int? Function()? departmentId, bool? highlightedOnly, EmployeeSort? sort}) =>
      EmployeeQuery(
        search: search ?? this.search,
        status: status != null ? status() : this.status,
        departmentId: departmentId != null ? departmentId() : this.departmentId,
        highlightedOnly: highlightedOnly ?? this.highlightedOnly,
        sort: sort ?? this.sort,
      );

  @override
  List<Object?> get props => [search, status, departmentId, highlightedOnly, sort];
}
