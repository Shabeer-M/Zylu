import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../../core/error/failure.dart';
import '../../../domain/entities/employee.dart';
import '../../../domain/usecases/delete_employee.dart';
import '../../../domain/usecases/get_employee.dart';

sealed class EmployeeDetailEvent extends Equatable {
  const EmployeeDetailEvent();

  @override
  List<Object?> get props => [];
}

final class EmployeeDetailRequested extends EmployeeDetailEvent {
  const EmployeeDetailRequested();
}

final class EmployeeDeleteConfirmed extends EmployeeDetailEvent {
  const EmployeeDeleteConfirmed();
}

enum EmployeeDetailStatus { loading, loaded, notFound, failure, deleting, deleted }

final class EmployeeDetailState extends Equatable {
  const EmployeeDetailState({this.status = EmployeeDetailStatus.loading, this.employee, this.failure, this.deleteFailure});

  final EmployeeDetailStatus status;
  final Employee? employee;
  final Failure? failure;
  final Failure? deleteFailure;

  @override
  List<Object?> get props => [status, employee, failure, deleteFailure];
}

class EmployeeDetailBloc extends Bloc<EmployeeDetailEvent, EmployeeDetailState> {
  EmployeeDetailBloc(this._getEmployee, this._deleteEmployee, {required this.employeeId}) : super(const EmployeeDetailState()) {
    on<EmployeeDetailRequested>(_onRequested, transformer: restartable());
    on<EmployeeDeleteConfirmed>(_onDelete, transformer: droppable());
  }

  final GetEmployee _getEmployee;
  final DeleteEmployee _deleteEmployee;
  final int employeeId;

  Future<void> _onRequested(EmployeeDetailRequested event, Emitter<EmployeeDetailState> emit) async {
    emit(EmployeeDetailState(employee: state.employee));
    final result = await _getEmployee(employeeId);
    emit(result.fold(
      (failure) => EmployeeDetailState(status: failure is NotFoundFailure ? EmployeeDetailStatus.notFound : EmployeeDetailStatus.failure, failure: failure),
      (employee) => EmployeeDetailState(status: EmployeeDetailStatus.loaded, employee: employee),
    ));
  }

  Future<void> _onDelete(EmployeeDeleteConfirmed event, Emitter<EmployeeDetailState> emit) async {
    if (state.employee == null) return;
    emit(EmployeeDetailState(status: EmployeeDetailStatus.deleting, employee: state.employee));
    final result = await _deleteEmployee(employeeId);
    emit(result.fold(
      (failure) => failure is NotFoundFailure
          ? EmployeeDetailState(status: EmployeeDetailStatus.deleted, employee: state.employee)
          : EmployeeDetailState(status: EmployeeDetailStatus.loaded, employee: state.employee, deleteFailure: failure),
      (_) => EmployeeDetailState(status: EmployeeDetailStatus.deleted, employee: state.employee),
    ));
  }
}
