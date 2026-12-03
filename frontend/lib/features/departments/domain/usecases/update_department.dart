import '../../../../core/error/result.dart';
import '../entities/department_detail.dart';
import '../repositories/department_repository.dart';

class UpdateDepartment {
  const UpdateDepartment(this._repository);

  final DepartmentRepository _repository;

  Future<Result<DepartmentDetail>> call(int id, DepartmentDraft draft) => _repository.update(id, draft);
}
