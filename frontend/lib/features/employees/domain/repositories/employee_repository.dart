import '../../../../core/error/result.dart';
import '../../../../core/pagination/page.dart';
import '../entities/employee.dart';
import '../entities/employee_query.dart';

abstract interface class EmployeeRepository {
  Future<Result<Page<Employee>>> getEmployees(EmployeeQuery query, {required int page, int perPage = 20});
}
