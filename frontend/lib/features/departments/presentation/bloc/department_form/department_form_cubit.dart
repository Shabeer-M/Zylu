import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../../../../core/error/failure.dart';
import '../../../domain/entities/department_detail.dart';
import '../../../domain/usecases/create_department.dart';
import '../../../domain/usecases/update_department.dart';

enum DepartmentFormStatus { editing, submitting, saved, failure }

final class DepartmentFormState extends Equatable {
  const DepartmentFormState({this.status = DepartmentFormStatus.editing, this.saved, this.failure});

  final DepartmentFormStatus status;
  final DepartmentDetail? saved;
  final Failure? failure;

  bool get isSubmitting => status == DepartmentFormStatus.submitting;

  /// Field-level server messages (422), keyed by API field name.
  String? fieldError(String field) => failure is ValidationFailure ? (failure! as ValidationFailure).firstErrorFor(field) : null;

  @override
  List<Object?> get props => [status, saved, failure];
}

/// Creates (when [editingId] is null) or updates a department. Server validation (e.g. a taken
/// name) comes back as field errors; the dialog stays open so the administrator can fix them.
class DepartmentFormCubit extends Cubit<DepartmentFormState> {
  DepartmentFormCubit(this._create, this._update, {this.editingId}) : super(const DepartmentFormState());

  final CreateDepartment _create;
  final UpdateDepartment _update;
  final int? editingId;

  bool get isEditing => editingId != null;

  Future<void> submit(DepartmentDraft draft) async {
    if (state.isSubmitting) return;
    emit(const DepartmentFormState(status: DepartmentFormStatus.submitting));
    final result = isEditing ? await _update(editingId!, draft) : await _create(draft);
    emit(result.fold(
      (failure) => DepartmentFormState(status: DepartmentFormStatus.failure, failure: failure),
      (saved) => DepartmentFormState(status: DepartmentFormStatus.saved, saved: saved),
    ));
  }
}
