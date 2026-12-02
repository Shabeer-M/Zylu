import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../../core/error/failure.dart';
import '../../../domain/entities/employee_summary.dart';
import '../../../domain/usecases/get_employee_summary.dart';

final class EmployeeSummaryRequested extends Equatable {
  const EmployeeSummaryRequested();

  @override
  List<Object?> get props => [];
}

enum EmployeeSummaryStatus { loading, loaded, failure }

final class EmployeeSummaryState extends Equatable {
  const EmployeeSummaryState({this.status = EmployeeSummaryStatus.loading, this.summary, this.failure});

  final EmployeeSummaryStatus status;
  final EmployeeSummary? summary;
  final Failure? failure;

  @override
  List<Object?> get props => [status, summary, failure];
}

/// The directory header's headline numbers. A refresh keeps showing the last figures while the
/// new ones load, so the cards never flash.
class EmployeeSummaryBloc extends Bloc<EmployeeSummaryRequested, EmployeeSummaryState> {
  EmployeeSummaryBloc(GetEmployeeSummary getSummary) : super(const EmployeeSummaryState()) {
    on<EmployeeSummaryRequested>((event, emit) async {
      final result = await getSummary();
      emit(result.fold(
        (failure) => EmployeeSummaryState(status: EmployeeSummaryStatus.failure, summary: state.summary, failure: failure),
        (summary) => EmployeeSummaryState(status: EmployeeSummaryStatus.loaded, summary: summary),
      ));
    }, transformer: restartable());
  }
}
