import '../../../../core/error/result.dart';
import '../entities/employee.dart';
import '../entities/employee_draft.dart';
import '../repositories/employee_repository.dart';

class CreateEmployee {
  const CreateEmployee(this._repository);

  final EmployeeRepository _repository;

  Future<Result<Employee>> call(EmployeeDraft draft) => _repository.createEmployee(draft);
}
