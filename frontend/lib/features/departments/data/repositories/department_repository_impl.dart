import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../domain/entities/department.dart';
import '../../domain/repositories/department_repository.dart';
import '../datasources/department_remote_data_source.dart';

class DepartmentRepositoryImpl implements DepartmentRepository {
  DepartmentRepositoryImpl(this._remote);

  final DepartmentRemoteDataSource _remote;

  @override
  Future<Result<List<Department>>> getAll() async {
    try {
      return Success([for (final model in await _remote.fetchAll()) model.toEntity()]);
    } on DepartmentListTooLargeException {
      return const FailureResult(DepartmentListTooLargeFailure());
    } on AppException catch (e) {
      return FailureResult(e.toFailure());
    }
  }
}
