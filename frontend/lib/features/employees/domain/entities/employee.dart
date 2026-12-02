import 'package:equatable/equatable.dart';

import 'employment_status.dart';

class DepartmentRef extends Equatable {
  const DepartmentRef({required this.id, required this.name});

  final int id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}

/// An employee as served by the API. `yearsOfService` and `isHighlighted` are server-provided
/// facts for the API's business date; they are never computed on the device (BR-8, AC-42).
class Employee extends Equatable {
  const Employee({
    required this.id,
    required this.employeeCode,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.designation,
    required this.department,
    required this.joiningDate,
    required this.status,
    required this.yearsOfService,
    required this.isHighlighted,
  });

  final int id;
  final String employeeCode;
  final String firstName;
  final String lastName;
  final String email;
  final String? phone;
  final String designation;
  final DepartmentRef department;

  /// Date-only, UTC midnight.
  final DateTime joiningDate;
  final EmploymentStatus status;
  final int yearsOfService;
  final bool isHighlighted;

  String get fullName => '$firstName $lastName';

  bool get isActive => status == EmploymentStatus.active;

  @override
  List<Object?> get props =>
      [id, employeeCode, firstName, lastName, email, phone, designation, department, joiningDate, status, yearsOfService, isHighlighted];
}
