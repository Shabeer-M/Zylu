import '../../../../core/error/result.dart';
import '../entities/department_detail.dart';
import '../repositories/department_repository.dart';

class CreateDepartment {
  const CreateDepartment(this._repository);

  final DepartmentRepository _repository;

  Future<Result<DepartmentDetail>> call(DepartmentDraft draft) => _repository.create(draft);
}
