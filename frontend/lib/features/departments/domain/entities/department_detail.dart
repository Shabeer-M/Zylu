import 'package:equatable/equatable.dart';

/// A department as managed on the Departments screen (API_SPECIFICATION §6.1). `employeesCount`
/// is the API's per-request aggregate; it is displayed, never derived on the device.
class DepartmentDetail extends Equatable {
  const DepartmentDetail({required this.id, required this.name, required this.description, required this.employeesCount});

  final int id;
  final String name;
  final String? description;
  final int employeesCount;

  bool get hasEmployees => employeesCount > 0;

  @override
  List<Object?> get props => [id, name, description, employeesCount];
}

/// What the administrator enters when creating or editing a department.
class DepartmentDraft extends Equatable {
  const DepartmentDraft({required this.name, this.description});

  final String name;
  final String? description;

  @override
  List<Object?> get props => [name, description];
}

/// The department sort whitelist (API_SPECIFICATION §6.2).
enum DepartmentSort {
  name('name', 'Name (A–Z)'),
  nameDesc('-name', 'Name (Z–A)'),
  newest('-created_at', 'Newest first'),
  oldest('created_at', 'Oldest first');

  const DepartmentSort(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

class DepartmentQuery extends Equatable {
  const DepartmentQuery({this.search = '', this.sort = DepartmentSort.name});

  final String search;
  final DepartmentSort sort;

  bool get hasFilters => search.trim().isNotEmpty;

  DepartmentQuery copyWith({String? search, DepartmentSort? sort}) => DepartmentQuery(search: search ?? this.search, sort: sort ?? this.sort);

  @override
  List<Object?> get props => [search, sort];
}
