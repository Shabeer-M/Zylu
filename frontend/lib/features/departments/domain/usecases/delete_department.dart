import '../../../../core/error/result.dart';
import '../repositories/department_repository.dart';

class DeleteDepartment {
  const DeleteDepartment(this._repository);

  final DepartmentRepository _repository;

  Future<Result<void>> call(int id) => _repository.delete(id);
}
