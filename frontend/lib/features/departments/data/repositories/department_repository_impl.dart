import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/pagination/page.dart';
import '../../domain/entities/department.dart';
import '../../domain/entities/department_detail.dart';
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

  @override
  Future<Result<Page<DepartmentDetail>>> list(DepartmentQuery query, {required int page, required int perPage}) => _run(() async {
        final (models, meta) = await _remote.list(query, page: page, perPage: perPage);
        return Page(items: [for (final model in models) model.toEntity()], meta: meta);
      });

  @override
  Future<Result<DepartmentDetail>> create(DepartmentDraft draft) => _run(() async => (await _remote.create(draft)).toEntity());

  @override
  Future<Result<DepartmentDetail>> update(int id, DepartmentDraft draft) => _run(() async => (await _remote.update(id, draft)).toEntity());

  @override
  Future<Result<void>> delete(int id) => _run(() => _remote.delete(id));

  Future<Result<T>> _run<T>(Future<T> Function() call) async {
    try {
      return Success(await call());
    } on AppException catch (e) {
      return FailureResult(e.toFailure());
    }
  }
}
