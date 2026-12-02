import '../../../../core/error/result.dart';
import '../entities/department.dart';
import '../repositories/department_repository.dart';

class GetAllDepartments {
  const GetAllDepartments(this._repository);

  final DepartmentRepository _repository;

  Future<Result<List<Department>>> call() => _repository.getAll();
}
