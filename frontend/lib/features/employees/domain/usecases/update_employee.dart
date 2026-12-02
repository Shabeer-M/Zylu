import '../../../../core/error/result.dart';
import '../entities/employee.dart';
import '../entities/employee_draft.dart';
import '../repositories/employee_repository.dart';

class UpdateEmployee {
  const UpdateEmployee(this._repository);

  final EmployeeRepository _repository;

  Future<Result<Employee>> call(int id, EmployeeDraft draft) => _repository.updateEmployee(id, draft);
}
