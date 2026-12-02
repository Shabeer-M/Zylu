import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/error/result.dart';
import 'package:zylu_ems/core/pagination/page.dart';
import 'package:zylu_ems/features/employees/domain/entities/employee.dart';
import 'package:zylu_ems/features/employees/domain/entities/employee_query.dart';
import 'package:zylu_ems/features/employees/domain/entities/employment_status.dart';
import 'package:zylu_ems/features/employees/domain/repositories/employee_repository.dart';
import 'package:zylu_ems/features/employees/domain/usecases/get_employees.dart';
import 'package:zylu_ems/features/employees/presentation/bloc/employee_list/employee_list_bloc.dart';

import '../../helpers/fixtures.dart';

class _Repository extends Mock implements EmployeeRepository {}

void main() {
  setUpAll(() => registerFallbackValue(const EmployeeQuery()));

  late _Repository repository;

  setUp(() => repository = _Repository());

  EmployeeListBloc build() => EmployeeListBloc(GetEmployees(repository), searchDebounce: const Duration(milliseconds: 10));

  void stub({EmployeeQuery? query, int page = 1, required Result<Page<Employee>> result}) =>
      when(() => repository.getEmployees(query ?? any(), page: page, perPage: any(named: 'perPage'))).thenAnswer((_) async => result);

  blocTest<EmployeeListBloc, EmployeeListState>(
    'initial load succeeds',
    setUp: () => stub(result: Success(page([employee(1)], last: 2))),
    build: build,
    act: (bloc) => bloc.add(const EmployeeListStarted()),
    expect: () => [
      const EmployeeListState(status: EmployeeListStatus.loading),
      isA<EmployeeListState>().having((s) => s.status, 'status', EmployeeListStatus.success).having((s) => s.hasReachedEnd, 'end', false),
    ],
  );

  blocTest<EmployeeListBloc, EmployeeListState>(
    'no results is the empty state',
    setUp: () => stub(result: Success(page(const []))),
    build: build,
    act: (bloc) => bloc.add(const EmployeeListStarted()),
    skip: 1,
    expect: () => [isA<EmployeeListState>().having((s) => s.status, 'status', EmployeeListStatus.empty)],
  );

  blocTest<EmployeeListBloc, EmployeeListState>(
    'a failure exposes it for retry',
    setUp: () => stub(result: const FailureResult(NetworkFailure())),
    build: build,
    act: (bloc) => bloc.add(const EmployeeListStarted()),
    skip: 1,
    expect: () => [const EmployeeListState(status: EmployeeListStatus.failure, failure: NetworkFailure())],
  );

  blocTest<EmployeeListBloc, EmployeeListState>(
    'the next page is appended; at the end further requests are ignored',
    setUp: () {
      stub(page: 2, result: Success(page([employee(2)], current: 2, last: 2)));
    },
    build: build,
    seed: () => EmployeeListState(status: EmployeeListStatus.success, items: [employee(1)], meta: page([employee(1)], last: 2).meta),
    act: (bloc) async {
      bloc.add(const EmployeeNextPageRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const EmployeeNextPageRequested());
    },
    expect: () => [
      isA<EmployeeListState>().having((s) => s.isLoadingMore, 'loading more', true),
      isA<EmployeeListState>().having((s) => s.items.map((e) => e.id), 'ids', [1, 2]).having((s) => s.hasReachedEnd, 'end', true),
    ],
    verify: (_) => verify(() => repository.getEmployees(any(), page: 2, perPage: any(named: 'perPage'))).called(1),
  );

  blocTest<EmployeeListBloc, EmployeeListState>(
    'a load-more failure keeps the loaded items',
    setUp: () => stub(page: 2, result: const FailureResult(NetworkFailure())),
    build: build,
    seed: () => EmployeeListState(status: EmployeeListStatus.success, items: [employee(1)], meta: page([employee(1)], last: 2).meta),
    act: (bloc) => bloc.add(const EmployeeNextPageRequested()),
    skip: 1,
    expect: () => [
      isA<EmployeeListState>()
          .having((s) => s.items.length, 'items', 1)
          .having((s) => s.loadMoreFailure, 'loadMoreFailure', const NetworkFailure())
          .having((s) => s.isLoadingMore, 'loading', false),
    ],
  );

  blocTest<EmployeeListBloc, EmployeeListState>(
    'search is debounced and only the last text is requested, from page 1',
    setUp: () => stub(result: Success(page([employee(1)]))),
    build: build,
    act: (bloc) async {
      bloc
        ..add(const EmployeeSearchChanged('r'))
        ..add(const EmployeeSearchChanged('ra'))
        ..add(const EmployeeSearchChanged('rao'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    },
    verify: (_) {
      verify(() => repository.getEmployees(const EmployeeQuery(search: 'rao'), page: 1, perPage: any(named: 'perPage'))).called(1);
      verifyNever(() => repository.getEmployees(const EmployeeQuery(search: 'r'), page: any(named: 'page'), perPage: any(named: 'perPage')));
    },
  );

  blocTest<EmployeeListBloc, EmployeeListState>(
    'filters reload page 1 with every filter combined, and clearing keeps only the sort',
    setUp: () => stub(result: Success(page([employee(1)]))),
    build: build,
    act: (bloc) async {
      bloc.add(const EmployeeFiltersChanged(status: EmploymentStatus.active, departmentId: 3, highlightedOnly: true, sort: EmployeeSort.joiningDateDesc));
      await Future<void>.delayed(const Duration(milliseconds: 5));
      bloc.add(const EmployeeFiltersCleared());
    },
    verify: (_) {
      verify(() => repository.getEmployees(
            const EmployeeQuery(status: EmploymentStatus.active, departmentId: 3, highlightedOnly: true, sort: EmployeeSort.joiningDateDesc),
            page: 1,
            perPage: any(named: 'perPage'),
          )).called(1);
      verify(() => repository.getEmployees(const EmployeeQuery(sort: EmployeeSort.joiningDateDesc), page: 1, perPage: any(named: 'perPage'))).called(1);
    },
  );
}
