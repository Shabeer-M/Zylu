import '../../../../core/error/result.dart';
import '../entities/employee.dart';
import '../repositories/employee_repository.dart';

class GetEmployee {
  const GetEmployee(this._repository);

  final EmployeeRepository _repository;

  Future<Result<Employee>> call(int id) => _repository.getEmployee(id);
}
