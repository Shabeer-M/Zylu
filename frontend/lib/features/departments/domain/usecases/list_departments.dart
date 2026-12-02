import '../../../../core/error/result.dart';
import '../../../../core/pagination/page.dart';
import '../entities/department_detail.dart';
import '../repositories/department_repository.dart';

class ListDepartments {
  const ListDepartments(this._repository);

  final DepartmentRepository _repository;

  Future<Result<Page<DepartmentDetail>>> call(DepartmentQuery query, {required int page, required int perPage}) => _repository.list(query, page: page, perPage: perPage);
}
