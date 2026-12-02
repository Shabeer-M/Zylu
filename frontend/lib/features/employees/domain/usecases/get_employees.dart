import '../../../../core/error/result.dart';
import '../../../../core/pagination/page.dart';
import '../entities/employee.dart';
import '../entities/employee_query.dart';
import '../repositories/employee_repository.dart';

class GetEmployees {
  const GetEmployees(this._repository);

  final EmployeeRepository _repository;

  Future<Result<Page<Employee>>> call(EmployeeQuery query, {required int page}) => _repository.getEmployees(query, page: page);
}
