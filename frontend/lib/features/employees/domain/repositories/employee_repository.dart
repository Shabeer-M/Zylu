import '../../../../core/error/result.dart';
import '../../../../core/pagination/page.dart';
import '../entities/employee.dart';
import '../entities/employee_draft.dart';
import '../entities/employee_query.dart';
import '../entities/employee_summary.dart';

abstract interface class EmployeeRepository {
  Future<Result<Page<Employee>>> getEmployees(EmployeeQuery query, {required int page, int perPage = 20});

  /// Headline totals for the directory (all, active, inactive, long-service), from the API.
  Future<Result<EmployeeSummary>> getSummary();

  Future<Result<Employee>> getEmployee(int id);

  Future<Result<Employee>> createEmployee(EmployeeDraft draft);

  Future<Result<Employee>> updateEmployee(int id, EmployeeDraft draft);

  /// Hard delete (D4).
  Future<Result<void>> deleteEmployee(int id);
}
