import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../../core/error/failure.dart';
import '../../../domain/entities/department.dart';
import '../../../domain/usecases/get_all_departments.dart';

final class DepartmentOptionsRequested extends Equatable {
  const DepartmentOptionsRequested();

  @override
  List<Object?> get props => [];
}

enum DepartmentOptionsStatus { initial, loading, success, failure }

final class DepartmentOptionsState extends Equatable {
  const DepartmentOptionsState({this.status = DepartmentOptionsStatus.initial, this.departments = const [], this.failure});

  final DepartmentOptionsStatus status;
  final List<Department> departments;
  final Failure? failure;

  @override
  List<Object?> get props => [status, departments, failure];
}

/// The complete department list, loaded once per employees shell and shared by the list filter
/// and the employee form (ARCHITECTURE §4.4). Read-only: no department screens (FF-16).
class DepartmentOptionsBloc extends Bloc<DepartmentOptionsRequested, DepartmentOptionsState> {
  DepartmentOptionsBloc(GetAllDepartments getAll) : super(const DepartmentOptionsState()) {
    on<DepartmentOptionsRequested>((event, emit) async {
      emit(DepartmentOptionsState(status: DepartmentOptionsStatus.loading, departments: state.departments));
      final result = await getAll();
      emit(result.fold(
        (failure) => DepartmentOptionsState(status: DepartmentOptionsStatus.failure, failure: failure),
        (departments) => DepartmentOptionsState(status: DepartmentOptionsStatus.success, departments: departments),
      ));
    }, transformer: droppable());
  }
}
