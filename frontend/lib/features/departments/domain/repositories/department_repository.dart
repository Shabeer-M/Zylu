import '../../../../core/error/result.dart';
import '../entities/department.dart';

abstract interface class DepartmentRepository {
  /// Every department, sorted by name, never truncated (TR6, AC-48).
  Future<Result<List<Department>>> getAll();
}
