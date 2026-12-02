import '../../../../core/error/result.dart';
import '../entities/employee_summary.dart';
import '../repositories/employee_repository.dart';

class GetEmployeeSummary {
  const GetEmployeeSummary(this._repository);

  final EmployeeRepository _repository;

  Future<Result<EmployeeSummary>> call() => _repository.getSummary();
}
