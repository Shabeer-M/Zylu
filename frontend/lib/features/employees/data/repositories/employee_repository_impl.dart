import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/pagination/page.dart';
import '../../domain/entities/employee.dart';
import '../../domain/entities/employee_query.dart';
import '../../domain/repositories/employee_repository.dart';
import '../datasources/employee_remote_data_source.dart';

class EmployeeRepositoryImpl implements EmployeeRepository {
  EmployeeRepositoryImpl(this._remote);

  final EmployeeRemoteDataSource _remote;

  @override
  Future<Result<Page<Employee>>> getEmployees(EmployeeQuery query, {required int page, int perPage = 20}) => _run(() async {
        final (models, meta) = await _remote.list(query, page: page, perPage: perPage);
        return Page(items: [for (final model in models) model.toEntity()], meta: meta);
      });

  Future<Result<T>> _run<T>(Future<T> Function() call) async {
    try {
      return Success(await call());
    } on AppException catch (e) {
      return FailureResult(e.toFailure());
    } on TypeError {
      return const FailureResult(ServerFailure('Unexpected response from the server.'));
    }
  }
}
