import '../../../../core/error/result.dart';
import '../repositories/employee_repository.dart';

class DeleteEmployee {
  const DeleteEmployee(this._repository);

  final EmployeeRepository _repository;

  Future<Result<void>> call(int id) => _repository.deleteEmployee(id);
}
