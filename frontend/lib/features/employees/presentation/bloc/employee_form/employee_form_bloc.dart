import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../../core/error/failure.dart';
import '../../../domain/entities/employee.dart';
import '../../../domain/entities/employee_draft.dart';
import '../../../domain/usecases/create_employee.dart';
import '../../../domain/usecases/get_employee.dart';
import '../../../domain/usecases/update_employee.dart';

sealed class EmployeeFormEvent extends Equatable {
  const EmployeeFormEvent();

  @override
  List<Object?> get props => [];
}

/// Loads the employee being edited (no-op when creating).
final class EmployeeFormStarted extends EmployeeFormEvent {
  const EmployeeFormStarted();
}

final class EmployeeFormSubmitted extends EmployeeFormEvent {
  const EmployeeFormSubmitted(this.draft);

  final EmployeeDraft draft;

  @override
  List<Object?> get props => [draft];
}

enum EmployeeFormStatus { loading, ready, loadFailure, submitting, success }

final class EmployeeFormState extends Equatable {
  const EmployeeFormState({this.status = EmployeeFormStatus.ready, this.initial, this.saved, this.failure, this.fieldErrors = const {}});

  final EmployeeFormStatus status;

  /// The employee being edited (null when creating).
  final Employee? initial;
  final Employee? saved;
  final Failure? failure;

  /// Server validation errors keyed by API field name (FF-09).
  final Map<String, List<String>> fieldErrors;

  @override
  List<Object?> get props => [status, initial, saved, failure, fieldErrors];
}

class EmployeeFormBloc extends Bloc<EmployeeFormEvent, EmployeeFormState> {
  EmployeeFormBloc(this._getEmployee, this._createEmployee, this._updateEmployee, {this.employeeId})
      : super(EmployeeFormState(status: employeeId == null ? EmployeeFormStatus.ready : EmployeeFormStatus.loading)) {
    on<EmployeeFormStarted>(_onStarted);
    on<EmployeeFormSubmitted>(_onSubmitted, transformer: droppable());
  }

  final GetEmployee _getEmployee;
  final CreateEmployee _createEmployee;
  final UpdateEmployee _updateEmployee;
  final int? employeeId;

  bool get isEditing => employeeId != null;

  Future<void> _onStarted(EmployeeFormStarted event, Emitter<EmployeeFormState> emit) async {
    if (employeeId == null) return;
    emit(const EmployeeFormState(status: EmployeeFormStatus.loading));
    final result = await _getEmployee(employeeId!);
    emit(result.fold(
      (failure) => EmployeeFormState(status: EmployeeFormStatus.loadFailure, failure: failure),
      (employee) => EmployeeFormState(initial: employee),
    ));
  }

  Future<void> _onSubmitted(EmployeeFormSubmitted event, Emitter<EmployeeFormState> emit) async {
    emit(EmployeeFormState(status: EmployeeFormStatus.submitting, initial: state.initial));
    final result = employeeId == null ? await _createEmployee(event.draft) : await _updateEmployee(employeeId!, event.draft);
    emit(result.fold(
      (failure) => EmployeeFormState(
        initial: state.initial,
        failure: failure,
        fieldErrors: failure is ValidationFailure ? failure.fieldErrors : const {},
      ),
      (employee) => EmployeeFormState(status: EmployeeFormStatus.success, initial: state.initial, saved: employee),
    ));
  }
}
