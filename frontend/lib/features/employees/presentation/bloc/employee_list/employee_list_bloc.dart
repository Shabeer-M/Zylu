import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../../core/error/failure.dart';
import '../../../../../core/pagination/page.dart';
import '../../../../../core/utils/debounce.dart';
import '../../../domain/entities/employee.dart';
import '../../../domain/entities/employee_query.dart';
import '../../../domain/entities/employment_status.dart';
import '../../../domain/usecases/get_employees.dart';

sealed class EmployeeListEvent extends Equatable {
  const EmployeeListEvent();

  @override
  List<Object?> get props => [];
}

final class EmployeeListStarted extends EmployeeListEvent {
  const EmployeeListStarted();
}

/// Pull-to-refresh, retry, or returning from create/edit/delete.
final class EmployeeListRefreshed extends EmployeeListEvent {
  const EmployeeListRefreshed();
}

final class EmployeeSearchChanged extends EmployeeListEvent {
  const EmployeeSearchChanged(this.text);

  final String text;

  @override
  List<Object?> get props => [text];
}

final class EmployeeFiltersChanged extends EmployeeListEvent {
  const EmployeeFiltersChanged({required this.status, required this.departmentId, required this.highlightedOnly, required this.sort});

  final EmploymentStatus? status;
  final int? departmentId;
  final bool highlightedOnly;
  final EmployeeSort sort;

  @override
  List<Object?> get props => [status, departmentId, highlightedOnly, sort];
}

final class EmployeeFiltersCleared extends EmployeeListEvent {
  const EmployeeFiltersCleared();
}

final class EmployeeNextPageRequested extends EmployeeListEvent {
  const EmployeeNextPageRequested();
}

enum EmployeeListStatus { initial, loading, success, empty, failure }

final class EmployeeListState extends Equatable {
  const EmployeeListState({
    this.status = EmployeeListStatus.initial,
    this.items = const [],
    this.query = const EmployeeQuery(),
    this.meta,
    this.isLoadingMore = false,
    this.loadMoreFailure,
    this.failure,
  });

  final EmployeeListStatus status;
  final List<Employee> items;
  final EmployeeQuery query;
  final PageMeta? meta;
  final bool isLoadingMore;
  final Failure? loadMoreFailure;
  final Failure? failure;

  bool get hasReachedEnd => meta == null || !meta!.hasMore;

  EmployeeListState copyWith({
    EmployeeListStatus? status,
    List<Employee>? items,
    EmployeeQuery? query,
    PageMeta? meta,
    bool? isLoadingMore,
    Failure? Function()? loadMoreFailure,
    Failure? Function()? failure,
  }) =>
      EmployeeListState(
        status: status ?? this.status,
        items: items ?? this.items,
        query: query ?? this.query,
        meta: meta ?? this.meta,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
        loadMoreFailure: loadMoreFailure != null ? loadMoreFailure() : this.loadMoreFailure,
        failure: failure != null ? failure() : this.failure,
      );

  @override
  List<Object?> get props => [status, items, query, meta, isLoadingMore, loadMoreFailure, failure];
}

/// ARCHITECTURE §4.4: restartable loads (search/filters cancel in-flight work), 350 ms search
/// debounce, droppable pagination that is ignored while loading or at the end.
class EmployeeListBloc extends Bloc<EmployeeListEvent, EmployeeListState> {
  EmployeeListBloc(this._getEmployees, {Duration searchDebounce = const Duration(milliseconds: 350)}) : super(const EmployeeListState()) {
    on<EmployeeListStarted>((event, emit) => _load(emit, state.query), transformer: restartable());
    on<EmployeeListRefreshed>((event, emit) => _load(emit, state.query), transformer: restartable());
    on<EmployeeSearchChanged>((event, emit) => _load(emit, state.query.copyWith(search: event.text)), transformer: debounceRestartable(searchDebounce));
    on<EmployeeFiltersChanged>(
      (event, emit) => _load(
        emit,
        state.query.copyWith(status: () => event.status, departmentId: () => event.departmentId, highlightedOnly: event.highlightedOnly, sort: event.sort),
      ),
      transformer: restartable(),
    );
    on<EmployeeFiltersCleared>((event, emit) => _load(emit, EmployeeQuery(sort: state.query.sort)), transformer: restartable());
    on<EmployeeNextPageRequested>(_onNextPage, transformer: droppable());
  }

  final GetEmployees _getEmployees;

  Future<void> _load(Emitter<EmployeeListState> emit, EmployeeQuery query) async {
    emit(EmployeeListState(status: EmployeeListStatus.loading, query: query, items: state.items));
    final result = await _getEmployees(query, page: 1);
    emit(result.fold(
      (failure) => EmployeeListState(status: EmployeeListStatus.failure, query: query, failure: failure),
      (page) => EmployeeListState(
        status: page.items.isEmpty ? EmployeeListStatus.empty : EmployeeListStatus.success,
        query: query,
        items: page.items,
        meta: page.meta,
      ),
    ));
  }

  Future<void> _onNextPage(EmployeeNextPageRequested event, Emitter<EmployeeListState> emit) async {
    if (state.status != EmployeeListStatus.success || state.hasReachedEnd || state.isLoadingMore) return;
    emit(state.copyWith(isLoadingMore: true, loadMoreFailure: () => null));
    final result = await _getEmployees(state.query, page: state.meta!.currentPage + 1);
    emit(result.fold(
      (failure) => state.copyWith(isLoadingMore: false, loadMoreFailure: () => failure),
      (page) {
        final known = {for (final e in state.items) e.id};
        return state.copyWith(
          isLoadingMore: false,
          items: [...state.items, ...page.items.where((e) => !known.contains(e.id))],
          meta: page.meta,
        );
      },
    ));
  }
}
