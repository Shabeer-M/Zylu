import '../../../../core/error/result.dart';
import '../../../../core/pagination/page.dart';
import '../entities/department.dart';
import '../entities/department_detail.dart';

abstract interface class DepartmentRepository {
  /// Every department, sorted by name, never truncated (TR6, AC-48). Used by dropdowns.
  Future<Result<List<Department>>> getAll();

  /// One page of departments for the management screen (API_SPECIFICATION §6.2).
  Future<Result<Page<DepartmentDetail>>> list(DepartmentQuery query, {required int page, required int perPage});

  Future<Result<DepartmentDetail>> create(DepartmentDraft draft);

  Future<Result<DepartmentDetail>> update(int id, DepartmentDraft draft);

  /// 409 DEPARTMENT_HAS_EMPLOYEES comes back as a [ConflictFailure]; nothing changes then.
  Future<Result<void>> delete(int id);
}
