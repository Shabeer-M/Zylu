import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/pagination/page.dart';
import '../../domain/entities/employee.dart';
import '../../domain/entities/employee_query.dart';
import '../../domain/entities/employee_summary.dart';
import '../../domain/entities/employment_status.dart';
import '../../domain/repositories/employee_repository.dart';
import '../../domain/entities/employee_draft.dart';
import '../datasources/employee_remote_data_source.dart';
import '../models/employee_draft_model.dart';

class EmployeeRepositoryImpl implements EmployeeRepository {
  EmployeeRepositoryImpl(this._remote);

  final EmployeeRemoteDataSource _remote;

  @override
  Future<Result<Page<Employee>>> getEmployees(EmployeeQuery query, {required int page, int perPage = 20}) => _run(() async {
        final (models, meta) = await _remote.list(query, page: page, perPage: perPage);
        return Page(items: [for (final model in models) model.toEntity()], meta: meta);
      });

  @override
  Future<Result<EmployeeSummary>> getSummary() => _run(() async {
        // Four one-row requests: only the pagination totals are used.
        Future<int> total(EmployeeQuery query) async => (await _remote.list(query, page: 1, perPage: 1)).$2.total;
        final totals = await Future.wait([
          total(const EmployeeQuery()),
          total(const EmployeeQuery(status: EmploymentStatus.active)),
          total(const EmployeeQuery(status: EmploymentStatus.inactive)),
          total(const EmployeeQuery(highlightedOnly: true)),
        ]);
        return EmployeeSummary(total: totals[0], active: totals[1], inactive: totals[2], longService: totals[3]);
      });

  @override
  Future<Result<Employee>> getEmployee(int id) => _run(() async => (await _remote.get(id)).toEntity());

  @override
  Future<Result<Employee>> createEmployee(EmployeeDraft draft) => _run(() async => (await _remote.create(EmployeeDraftModel(draft))).toEntity());

  @override
  Future<Result<Employee>> updateEmployee(int id, EmployeeDraft draft) =>
      _run(() async => (await _remote.update(id, EmployeeDraftModel(draft))).toEntity());

  @override
  Future<Result<void>> deleteEmployee(int id) => _run(() => _remote.delete(id));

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
