import 'package:equatable/equatable.dart';

import '../../../employees/domain/entities/employee.dart';

/// The admin dashboard figures as served by GET /dashboard/summary. Every number is a backend
/// count for one business date; the device displays them and never recomputes eligibility (BR-8).
class DashboardSummary extends Equatable {
  const DashboardSummary({
    required this.totalEmployees,
    required this.activeEmployees,
    required this.inactiveEmployees,
    required this.longServiceEmployees,
    required this.totalDepartments,
    required this.recentEmployees,
    required this.asOf,
  });

  final int totalEmployees;
  final int activeEmployees;
  final int inactiveEmployees;

  /// Active employees with more than five calendar years of service (the API's `is_highlighted` set).
  final int longServiceEmployees;
  final int totalDepartments;

  /// The most recently joined employees, newest first.
  final List<Employee> recentEmployees;

  /// The API's business date (`YYYY-MM-DD`).
  final String asOf;

  @override
  List<Object?> get props => [totalEmployees, activeEmployees, inactiveEmployees, longServiceEmployees, totalDepartments, recentEmployees, asOf];
}
