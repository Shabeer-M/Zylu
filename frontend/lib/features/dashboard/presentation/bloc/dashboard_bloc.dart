import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/error/failure.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../../domain/usecases/get_dashboard_summary.dart';

final class DashboardRequested extends Equatable {
  const DashboardRequested();

  @override
  List<Object?> get props => [];
}

enum DashboardStatus { loading, loaded, failure }

final class DashboardState extends Equatable {
  const DashboardState({this.status = DashboardStatus.loading, this.summary, this.failure});

  final DashboardStatus status;
  final DashboardSummary? summary;
  final Failure? failure;

  @override
  List<Object?> get props => [status, summary, failure];
}

/// Loads the dashboard figures. A refresh keeps the last figures on screen while new ones load,
/// and a failed refresh keeps them too (the page shows a retry banner above them).
class DashboardBloc extends Bloc<DashboardRequested, DashboardState> {
  DashboardBloc(GetDashboardSummary getSummary) : super(const DashboardState()) {
    on<DashboardRequested>((event, emit) async {
      if (state.summary == null) emit(const DashboardState());
      final result = await getSummary();
      emit(result.fold(
        (failure) => DashboardState(status: DashboardStatus.failure, summary: state.summary, failure: failure),
        (summary) => DashboardState(status: DashboardStatus.loaded, summary: summary),
      ));
    }, transformer: restartable());
  }
}
