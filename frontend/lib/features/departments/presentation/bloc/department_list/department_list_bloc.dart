import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';

import '../../../../../core/error/failure.dart';
import '../../../../../core/pagination/page.dart';
import '../../../../../core/utils/debounce.dart';
import '../../../domain/entities/department_detail.dart';
import '../../../domain/usecases/delete_department.dart';
import '../../../domain/usecases/list_departments.dart';

sealed class DepartmentListEvent extends Equatable {
  const DepartmentListEvent();

  @override
  List<Object?> get props => [];
}

final class DepartmentListStarted extends DepartmentListEvent {
  const DepartmentListStarted();
}

/// Retry, or returning from a create/edit.
final class DepartmentListRefreshed extends DepartmentListEvent {
  const DepartmentListRefreshed();
}

final class DepartmentSearchChanged extends DepartmentListEvent {
  const DepartmentSearchChanged(this.text);

  final String text;

  @override
  List<Object?> get props => [text];
}

final class DepartmentSortChanged extends DepartmentListEvent {
  const DepartmentSortChanged(this.sort);

  final DepartmentSort sort;

  @override
  List<Object?> get props => [sort];
}

final class DepartmentPageChanged extends DepartmentListEvent {
  const DepartmentPageChanged(this.page);

  final int page;

  @override
  List<Object?> get props => [page];
}

final class DepartmentDeleteRequested extends DepartmentListEvent {
  const DepartmentDeleteRequested(this.department);

  final DepartmentDetail department;

  @override
  List<Object?> get props => [department];
}

enum DepartmentListStatus { initial, loading, success, empty, failure }

enum DepartmentNoticeKind { deleted, deleteBlocked, deleteFailed }

/// A one-off outcome the page turns into a snackbar. [serial] makes every notice distinct, so a
/// listener fires once per delete even when two outcomes look alike.
final class DepartmentNotice extends Equatable {
  const DepartmentNotice(this.kind, this.message, this.serial);

  final DepartmentNoticeKind kind;
  final String message;
  final int serial;

  @override
  List<Object?> get props => [kind, message, serial];
}

final class DepartmentListState extends Equatable {
  const DepartmentListState({
    this.status = DepartmentListStatus.initial,
    this.items = const [],
    this.query = const DepartmentQuery(),
    this.meta,
    this.isRefreshing = false,
    this.deletingId,
    this.notice,
    this.failure,
  });

  final DepartmentListStatus status;
  final List<DepartmentDetail> items;
  final DepartmentQuery query;
  final PageMeta? meta;

  /// A page change or reload is in flight while the previous rows stay visible.
  final bool isRefreshing;
  final int? deletingId;
  final DepartmentNotice? notice;
  final Failure? failure;

  int get currentPage => meta?.currentPage ?? 1;

  DepartmentListState copyWith({
    DepartmentListStatus? status,
    List<DepartmentDetail>? items,
    DepartmentQuery? query,
    PageMeta? meta,
    bool? isRefreshing,
    int? Function()? deletingId,
    DepartmentNotice? notice,
    Failure? Function()? failure,
  }) =>
      DepartmentListState(
        status: status ?? this.status,
        items: items ?? this.items,
        query: query ?? this.query,
        meta: meta ?? this.meta,
        isRefreshing: isRefreshing ?? this.isRefreshing,
        deletingId: deletingId != null ? deletingId() : this.deletingId,
        notice: notice ?? this.notice,
        failure: failure != null ? failure() : this.failure,
      );

  @override
  List<Object?> get props => [status, items, query, meta, isRefreshing, deletingId, notice, failure];
}

/// Departments management list: restartable loads, a 350 ms search debounce, page navigation and
/// delete with its conflict handled (409 DEPARTMENT_HAS_EMPLOYEES leaves everything unchanged).
class DepartmentListBloc extends Bloc<DepartmentListEvent, DepartmentListState> {
  DepartmentListBloc(this._listDepartments, this._deleteDepartment, {Duration searchDebounce = const Duration(milliseconds: 350)}) : super(const DepartmentListState()) {
    on<DepartmentListStarted>((event, emit) => _load(emit, state.query, 1), transformer: restartable());
    on<DepartmentListRefreshed>((event, emit) => _load(emit, state.query, state.currentPage), transformer: restartable());
    on<DepartmentSearchChanged>((event, emit) => _load(emit, state.query.copyWith(search: event.text), 1), transformer: debounceRestartable(searchDebounce));
    on<DepartmentSortChanged>((event, emit) => _load(emit, state.query.copyWith(sort: event.sort), 1), transformer: restartable());
    on<DepartmentPageChanged>((event, emit) => _load(emit, state.query, event.page), transformer: restartable());
    on<DepartmentDeleteRequested>(_delete, transformer: droppable());
  }

  static const pageSize = 10;

  final ListDepartments _listDepartments;
  final DeleteDepartment _deleteDepartment;
  int _noticeSerial = 0;

  Future<void> _load(Emitter<DepartmentListState> emit, DepartmentQuery query, int page) async {
    final hadRows = state.items.isNotEmpty;
    emit(state.copyWith(
      status: hadRows ? state.status : DepartmentListStatus.loading,
      query: query,
      isRefreshing: hadRows,
      failure: () => null,
    ));

    final result = await _listDepartments(query, page: page, perPage: pageSize);
    result.fold(
      (failure) => emit(state.copyWith(status: DepartmentListStatus.failure, isRefreshing: false, failure: () => failure)),
      (loaded) => emit(state.copyWith(
        status: loaded.items.isEmpty ? DepartmentListStatus.empty : DepartmentListStatus.success,
        items: loaded.items,
        meta: loaded.meta,
        isRefreshing: false,
        failure: () => null,
      )),
    );
  }

  Future<void> _delete(DepartmentDeleteRequested event, Emitter<DepartmentListState> emit) async {
    emit(state.copyWith(deletingId: () => event.department.id));
    final result = await _deleteDepartment(event.department.id);

    DepartmentNotice notice(DepartmentNoticeKind kind, String message) => DepartmentNotice(kind, message, ++_noticeSerial);

    final failure = result.fold<Failure?>((failure) => failure, (_) => null);
    if (failure == null) {
      emit(state.copyWith(deletingId: () => null, notice: notice(DepartmentNoticeKind.deleted, '${event.department.name} was deleted.')));
      // Reload; if that emptied the last page, step back one page.
      final page = state.items.length == 1 && state.currentPage > 1 ? state.currentPage - 1 : state.currentPage;
      await _load(emit, state.query, page);
      return;
    }

    final blocked = failure is ConflictFailure && failure.code == 'DEPARTMENT_HAS_EMPLOYEES';
    emit(state.copyWith(
      deletingId: () => null,
      notice: blocked
          ? notice(DepartmentNoticeKind.deleteBlocked, '${event.department.name} still has ${event.department.employeesCount} employee${event.department.employeesCount == 1 ? '' : 's'}. Move or delete them first.')
          : notice(DepartmentNoticeKind.deleteFailed, failure.message),
    ));
    if (blocked) {
      // The count may have changed since the list was loaded; refresh so the screen tells the truth.
      await _load(emit, state.query, state.currentPage);
    }
  }
}
