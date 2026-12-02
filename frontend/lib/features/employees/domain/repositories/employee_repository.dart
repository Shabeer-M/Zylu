import '../../../../core/error/result.dart';
import '../../../../core/pagination/page.dart';
import '../entities/employee.dart';
import '../entities/employee_draft.dart';
import '../entities/employee_query.dart';

abstract interface class EmployeeRepository {
  Future<Result<Page<Employee>>> getEmployees(EmployeeQuery query, {required int page, int perPage = 20});

  Future<Result<Employee>> getEmployee(int id);

  Future<Result<Employee>> createEmployee(EmployeeDraft draft);

  Future<Result<Employee>> updateEmployee(int id, EmployeeDraft draft);

  /// Hard delete (D4).
  Future<Result<void>> deleteEmployee(int id);
}
