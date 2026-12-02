import 'package:equatable/equatable.dart';

import 'employment_status.dart';

/// What the administrator submits for create or full-replacement update (API_SPECIFICATION §5.4).
class EmployeeDraft extends Equatable {
  const EmployeeDraft({
    required this.employeeCode,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.designation,
    required this.departmentId,
    required this.joiningDate,
    required this.status,
  });

  final String employeeCode;
  final String firstName;
  final String lastName;
  final String email;
  final String? phone;
  final String designation;
  final int departmentId;
  final DateTime joiningDate;
  final EmploymentStatus status;

  @override
  List<Object?> get props => [employeeCode, firstName, lastName, email, phone, designation, departmentId, joiningDate, status];
}
