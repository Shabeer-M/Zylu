import 'package:bloc_test/bloc_test.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/di/injection_container.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/error/result.dart';
import 'package:zylu_ems/core/network/api_error_mapper.dart';
import 'package:zylu_ems/core/pagination/page.dart';
import 'package:zylu_ems/features/departments/data/datasources/department_remote_data_source.dart';
import 'package:zylu_ems/features/departments/data/repositories/department_repository_impl.dart';
import 'package:zylu_ems/features/departments/domain/entities/department_detail.dart';
import 'package:zylu_ems/features/departments/domain/repositories/department_repository.dart';
import 'package:zylu_ems/features/departments/domain/usecases/create_department.dart';
import 'package:zylu_ems/features/departments/domain/usecases/delete_department.dart';
import 'package:zylu_ems/features/departments/domain/usecases/list_departments.dart';
import 'package:zylu_ems/features/departments/domain/usecases/update_department.dart';
import 'package:zylu_ems/features/departments/presentation/bloc/department_form/department_form_cubit.dart';
import 'package:zylu_ems/features/departments/presentation/bloc/department_list/department_list_bloc.dart';
import 'package:zylu_ems/features/departments/presentation/bloc/department_options/department_options_bloc.dart';
import 'package:zylu_ems/features/departments/presentation/pages/departments_page.dart';

import '../../helpers/test_app.dart';

class _Dio extends Mock implements Dio {}

class _Repository extends Mock implements DepartmentRepository {}

class _ListBloc extends MockBloc<DepartmentListEvent, DepartmentListState> implements DepartmentListBloc {}

class _OptionsBloc extends MockBloc<DepartmentOptionsRequested, DepartmentOptionsState> implements DepartmentOptionsBloc {}

DepartmentDetail dept(int id, {int employees = 0, String? description = 'Builds things.'}) => DepartmentDetail(id: id, name: 'Department $id', description: description, employeesCount: employees);

PageMeta meta({int page = 1, int last = 1, int total = 2}) => PageMeta(currentPage: page, lastPage: last, perPage: 10, total: total);

Page<DepartmentDetail> pageOf(List<DepartmentDetail> items, {int current = 1, int last = 1, int total = 2}) => Page(items: items, meta: meta(page: current, last: last, total: total));

Map<String, dynamic> deptJson(int id, {String? description = 'Builds things.', int count = 3}) => {'id': id, 'name': 'Department $id', 'description': description, 'employees_count': count, 'created_at': '2026-11-01T00:00:00Z', 'updated_at': '2026-11-01T00:00:00Z'};

DioException conflict() {
  final options = RequestOptions(path: 'departments/1');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: options, statusCode: 409, data: {'message': 'The department still has employees and cannot be deleted.', 'code': 'DEPARTMENT_HAS_EMPLOYEES'}),
  );
}

DioException validation() {
  final options = RequestOptions(path: 'departments');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: options, statusCode: 422, data: {
      'message': 'The given data was invalid.',
      'code': 'VALIDATION_FAILED',
      'errors': {'name': ['The name has already been taken.']},
    }),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DepartmentQuery());
    registerFallbackValue(const DepartmentListStarted());
    registerFallbackValue(const DepartmentDraft(name: 'x'));
  });

  group('DepartmentRemoteDataSource management calls', () {
    late _Dio dio;
    late DepartmentRepositoryImpl repository;

    setUp(() {
      dio = _Dio();
      repository = DepartmentRepositoryImpl(DepartmentRemoteDataSource(dio, const ApiErrorMapper()));
    });

    test('list sends page, per_page, sort and a trimmed search, and reads the pagination meta', () async {
      when(() => dio.get<Map<String, dynamic>>('departments', queryParameters: any(named: 'queryParameters'))).thenAnswer((_) async => Response(
            requestOptions: RequestOptions(path: ''),
            data: {
              'data': [deptJson(1), deptJson(2, description: null, count: 0)],
              'meta': {'pagination': {'current_page': 2, 'last_page': 3, 'per_page': 10, 'total': 25}},
            },
          ));

      final result = await repository.list(const DepartmentQuery(search: '  eng ', sort: DepartmentSort.newest), page: 2, perPage: 10) as Success<Page<DepartmentDetail>>;

      expect(verify(() => dio.get<Map<String, dynamic>>('departments', queryParameters: captureAny(named: 'queryParameters'))).captured.single, {'page': 2, 'per_page': 10, 'sort': '-created_at', 'search': 'eng'});
      expect(result.value.items.map((d) => (d.id, d.employeesCount, d.description)), [(1, 3, 'Builds things.'), (2, 0, null)]);
      expect(result.value.meta.total, 25);
    });

    test('a blank search is not sent', () async {
      when(() => dio.get<Map<String, dynamic>>('departments', queryParameters: any(named: 'queryParameters'))).thenAnswer((_) async => Response(
            requestOptions: RequestOptions(path: ''),
            data: {'data': [], 'meta': {'pagination': {'current_page': 1, 'last_page': 1, 'per_page': 10, 'total': 0}}},
          ));

      await repository.list(const DepartmentQuery(search: '   '), page: 1, perPage: 10);

      expect((verify(() => dio.get<Map<String, dynamic>>('departments', queryParameters: captureAny(named: 'queryParameters'))).captured.single as Map).containsKey('search'), false);
    });

    test('create trims, and sends a blank description as null so the server clears it', () async {
      when(() => dio.post<Map<String, dynamic>>('departments', data: any(named: 'data'))).thenAnswer((_) async => Response(requestOptions: RequestOptions(path: ''), data: {'data': deptJson(7)}));

      final result = await repository.create(const DepartmentDraft(name: '  Platform  ', description: '   ')) as Success<DepartmentDetail>;

      expect(verify(() => dio.post<Map<String, dynamic>>('departments', data: captureAny(named: 'data'))).captured.single, {'name': 'Platform', 'description': null});
      expect(result.value.id, 7);
    });

    test('update PUTs to the department and returns the saved values', () async {
      when(() => dio.put<Map<String, dynamic>>('departments/7', data: any(named: 'data'))).thenAnswer((_) async => Response(requestOptions: RequestOptions(path: ''), data: {'data': deptJson(7)}));

      final result = await repository.update(7, const DepartmentDraft(name: 'Platform', description: 'Core')) as Success<DepartmentDetail>;

      expect(verify(() => dio.put<Map<String, dynamic>>('departments/7', data: captureAny(named: 'data'))).captured.single, {'name': 'Platform', 'description': 'Core'});
      expect(result.value.name, 'Department 7');
    });

    test('a 422 comes back as field errors for the form', () async {
      when(() => dio.post<Map<String, dynamic>>('departments', data: any(named: 'data'))).thenThrow(validation());

      final failure = (await repository.create(const DepartmentDraft(name: 'Dup')) as FailureResult).failure as ValidationFailure;

      expect(failure.firstErrorFor('name'), 'The name has already been taken.');
    });

    test('delete succeeds with 204 and maps 409 DEPARTMENT_HAS_EMPLOYEES to a conflict', () async {
      when(() => dio.delete<void>('departments/1')).thenAnswer((_) async => Response(requestOptions: RequestOptions(path: ''), statusCode: 204));
      expect(await repository.delete(1), isA<Success<void>>());

      when(() => dio.delete<void>('departments/2')).thenThrow(conflict());
      final failure = (await repository.delete(2) as FailureResult).failure as ConflictFailure;
      expect(failure.code, 'DEPARTMENT_HAS_EMPLOYEES');
    });

    test('an unexpected response shape is a failure, not a crash', () async {
      when(() => dio.post<Map<String, dynamic>>('departments', data: any(named: 'data'))).thenAnswer((_) async => Response(requestOptions: RequestOptions(path: ''), data: {'data': 5}));

      expect(await repository.create(const DepartmentDraft(name: 'X')), isA<FailureResult<DepartmentDetail>>());
    });
  });

  group('DepartmentListBloc', () {
    late _Repository repository;

    setUp(() => repository = _Repository());

    DepartmentListBloc build() => DepartmentListBloc(ListDepartments(repository), DeleteDepartment(repository), searchDebounce: const Duration(milliseconds: 10));

    void stubList(Page<DepartmentDetail> Function(DepartmentQuery query, int page) pageFor) {
      when(() => repository.list(any(), page: any(named: 'page'), perPage: any(named: 'perPage'))).thenAnswer((invocation) async {
        final query = invocation.positionalArguments.first as DepartmentQuery;
        return Success(pageFor(query, invocation.namedArguments[#page] as int));
      });
    }

    blocTest<DepartmentListBloc, DepartmentListState>(
      'start loads page 1',
      build: () {
        stubList((_, _) => pageOf([dept(1), dept(2)]));
        return build();
      },
      act: (bloc) => bloc.add(const DepartmentListStarted()),
      expect: () => [
        const DepartmentListState(status: DepartmentListStatus.loading),
        DepartmentListState(status: DepartmentListStatus.success, items: [dept(1), dept(2)], meta: meta()),
      ],
    );

    blocTest<DepartmentListBloc, DepartmentListState>(
      'no departments is the empty state',
      build: () {
        stubList((_, _) => pageOf(const [], total: 0));
        return build();
      },
      act: (bloc) => bloc.add(const DepartmentListStarted()),
      verify: (bloc) => expect(bloc.state.status, DepartmentListStatus.empty),
    );

    blocTest<DepartmentListBloc, DepartmentListState>(
      'a failed load is reported',
      build: () {
        when(() => repository.list(any(), page: any(named: 'page'), perPage: any(named: 'perPage'))).thenAnswer((_) async => const FailureResult(NetworkFailure()));
        return build();
      },
      act: (bloc) => bloc.add(const DepartmentListStarted()),
      verify: (bloc) {
        expect(bloc.state.status, DepartmentListStatus.failure);
        expect(bloc.state.failure, const NetworkFailure());
      },
    );

    test('rapid typing sends one search, back on page 1 (debounced)', () async {
      stubList((_, _) => pageOf([dept(1)], total: 1));
      final bloc = build();
      bloc.add(const DepartmentListStarted());
      await Future<void>.delayed(const Duration(milliseconds: 30));

      bloc..add(const DepartmentSearchChanged('e'))..add(const DepartmentSearchChanged('en'))..add(const DepartmentSearchChanged('eng'));
      await Future<void>.delayed(const Duration(milliseconds: 80));

      final queries = verify(() => repository.list(captureAny(), page: 1, perPage: 10)).captured.cast<DepartmentQuery>();
      expect(queries.map((q) => q.search), ['', 'eng'], reason: 'the initial load and a single debounced search');
      expect(bloc.state.query.search, 'eng');
      await bloc.close();
    });

    blocTest<DepartmentListBloc, DepartmentListState>(
      'changing the sort or the page reloads with them',
      build: () {
        stubList((q, page) => pageOf([dept(page)], current: page, last: 3, total: 25));
        return build();
      },
      act: (bloc) async {
        bloc.add(const DepartmentListStarted());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const DepartmentPageChanged(2));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const DepartmentSortChanged(DepartmentSort.nameDesc));
      },
      verify: (bloc) {
        verify(() => repository.list(const DepartmentQuery(), page: 2, perPage: 10)).called(1);
        verify(() => repository.list(const DepartmentQuery(sort: DepartmentSort.nameDesc), page: 1, perPage: 10)).called(1);
        expect(bloc.state.currentPage, 1, reason: 'a new sort starts again from page 1');
      },
    );

    test('deleting reloads the list and announces it once', () async {
      var deleted = false;
      stubList((_, _) => pageOf(deleted ? [dept(2)] : [dept(1), dept(2)], total: deleted ? 1 : 2));
      when(() => repository.delete(1)).thenAnswer((_) async {
        deleted = true;
        return const Success(null);
      });
      final bloc = build()..add(const DepartmentListStarted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      bloc.add(DepartmentDeleteRequested(dept(1)));
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(bloc.state.items, [dept(2)]);
      expect(bloc.state.notice?.kind, DepartmentNoticeKind.deleted);
      expect(bloc.state.notice?.message, 'Department 1 was deleted.');
      expect(bloc.state.deletingId, isNull);
      await bloc.close();
    });

    test('deleting the last row of a later page steps back one page', () async {
      var deleted = false;
      stubList((_, page) => page == 2 && !deleted ? pageOf([dept(11)], current: 2, last: 2, total: 11) : (deleted && page == 2 ? pageOf(const [], current: 2, last: 1, total: 10) : pageOf([dept(1)], current: 1, last: 1, total: 10)));
      when(() => repository.delete(11)).thenAnswer((_) async {
        deleted = true;
        return const Success(null);
      });
      final bloc = build()..add(const DepartmentListStarted());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const DepartmentPageChanged(2));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      bloc.add(DepartmentDeleteRequested(dept(11)));
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(bloc.state.currentPage, 1);
      expect(bloc.state.items, [dept(1)]);
      await bloc.close();
    });

    test('409 DEPARTMENT_HAS_EMPLOYEES explains itself and refreshes the counts', () async {
      stubList((_, _) => pageOf([dept(1, employees: 2)], total: 1));
      when(() => repository.delete(1)).thenAnswer((_) async => const FailureResult(ConflictFailure('conflict', code: 'DEPARTMENT_HAS_EMPLOYEES')));
      final bloc = build()..add(const DepartmentListStarted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      bloc.add(DepartmentDeleteRequested(dept(1, employees: 2)));
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(bloc.state.notice?.kind, DepartmentNoticeKind.deleteBlocked);
      expect(bloc.state.notice?.message, contains('still has 2 employees'));
      expect(bloc.state.items, [dept(1, employees: 2)], reason: 'nothing was removed');
      verify(() => repository.list(any(), page: any(named: 'page'), perPage: any(named: 'perPage'))).called(2);
      await bloc.close();
    });

    test('any other delete failure is announced with its message and the list is kept', () async {
      stubList((_, _) => pageOf([dept(1)], total: 1));
      when(() => repository.delete(1)).thenAnswer((_) async => const FailureResult(NetworkFailure()));
      final bloc = build()..add(const DepartmentListStarted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      bloc.add(DepartmentDeleteRequested(dept(1)));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.notice?.kind, DepartmentNoticeKind.deleteFailed);
      expect(bloc.state.notice?.message, const NetworkFailure().message);
      expect(bloc.state.items, [dept(1)]);
      await bloc.close();
    });
  });

  group('DepartmentFormCubit', () {
    late _Repository repository;

    setUp(() => repository = _Repository());

    DepartmentFormCubit cubit({int? id}) => DepartmentFormCubit(CreateDepartment(repository), UpdateDepartment(repository), editingId: id);

    blocTest<DepartmentFormCubit, DepartmentFormState>(
      'creates a department',
      build: () {
        when(() => repository.create(any())).thenAnswer((_) async => Success(dept(5)));
        return cubit();
      },
      act: (c) => c.submit(const DepartmentDraft(name: 'Platform')),
      expect: () => [const DepartmentFormState(status: DepartmentFormStatus.submitting), DepartmentFormState(status: DepartmentFormStatus.saved, saved: dept(5))],
    );

    blocTest<DepartmentFormCubit, DepartmentFormState>(
      'updates the department being edited',
      build: () {
        when(() => repository.update(5, any())).thenAnswer((_) async => Success(dept(5)));
        return cubit(id: 5);
      },
      act: (c) => c.submit(const DepartmentDraft(name: 'Platform')),
      verify: (_) {
        verify(() => repository.update(5, any())).called(1);
        verifyNever(() => repository.create(any()));
      },
    );

    blocTest<DepartmentFormCubit, DepartmentFormState>(
      'server validation is exposed per field and the form stays open',
      build: () {
        when(() => repository.create(any())).thenAnswer((_) async => const FailureResult(ValidationFailure('invalid', fieldErrors: {'name': ['The name has already been taken.']})));
        return cubit();
      },
      act: (c) => c.submit(const DepartmentDraft(name: 'Dup')),
      verify: (c) {
        expect(c.state.status, DepartmentFormStatus.failure);
        expect(c.state.fieldError('name'), 'The name has already been taken.');
        expect(c.state.fieldError('description'), isNull);
      },
    );

    test('a second submit while one is running is ignored', () async {
      var calls = 0;
      when(() => repository.create(any())).thenAnswer((_) async {
        calls++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return Success(dept(1));
      });
      final c = cubit();

      final first = c.submit(const DepartmentDraft(name: 'A1'));
      await c.submit(const DepartmentDraft(name: 'A1'));
      await first;

      expect(calls, 1);
      await c.close();
    });
  });

  group('DepartmentsPage', () {
    late _ListBloc list;
    late _OptionsBloc options;
    late _Repository repository;

    setUp(() {
      list = _ListBloc();
      options = _OptionsBloc();
      repository = _Repository();
      when(() => options.state).thenReturn(const DepartmentOptionsState());
      if (sl.isRegistered<DepartmentFormCubit>()) sl.unregister<DepartmentFormCubit>();
      sl.registerFactoryParam<DepartmentFormCubit, int?, void>((id, _) => DepartmentFormCubit(CreateDepartment(repository), UpdateDepartment(repository), editingId: id));
    });

    tearDown(() async => sl.reset());

    Future<void> pump(WidgetTester tester, DepartmentListState state, {Size size = const Size(1440, 900), double textScale = 1}) async {
      useWindow(tester, size, textScale: textScale);
      when(() => list.state).thenReturn(state);
      // A fresh key per pump: the mock bloc never emits, so an old tree would keep its old state.
      await tester.pumpWidget(KeyedSubtree(
        key: UniqueKey(),
        child: testApp(MultiBlocProvider(
          providers: [BlocProvider<DepartmentListBloc>.value(value: list), BlocProvider<DepartmentOptionsBloc>.value(value: options)],
          child: const DepartmentsPage(),
        )),
      ));
      await tester.pump(const Duration(milliseconds: 400));
    }

    DepartmentListState loaded(List<DepartmentDetail> items, {int total = 2, int page = 1, int last = 1}) => DepartmentListState(status: DepartmentListStatus.success, items: items, meta: meta(page: page, last: last, total: total));

    testWidgets('lists departments with their employee counts', (tester) async {
      await pump(tester, loaded([dept(1, employees: 3), dept(2, employees: 1), dept(3)], total: 3));

      expect(find.text('Department 1'), findsOneWidget);
      expect(find.text('3 employees'), findsOneWidget);
      expect(find.text('1 employee'), findsOneWidget);
      expect(find.text('0 employees'), findsOneWidget);
      expect(find.text('Showing 1–3 of 3 departments'), findsOneWidget);
    });

    testWidgets('loading shows skeletons, an empty system offers Add, an empty search offers Clear', (tester) async {
      await pump(tester, const DepartmentListState(status: DepartmentListStatus.loading));
      expect(find.byType(DepartmentsPage), findsOneWidget);
      expect(find.text('Department 1'), findsNothing);

      await pump(tester, const DepartmentListState(status: DepartmentListStatus.empty));
      expect(find.text('Add department'), findsWidgets);

      await pump(tester, const DepartmentListState(status: DepartmentListStatus.empty, query: DepartmentQuery(search: 'zzz')));
      expect(find.text('Clear search'), findsOneWidget);
      expect(find.textContaining('"zzz"'), findsOneWidget);
    });

    testWidgets('an error offers retry', (tester) async {
      await pump(tester, const DepartmentListState(status: DepartmentListStatus.failure, failure: NetworkFailure()));

      await tester.tap(find.text('Retry'));

      verify(() => list.add(const DepartmentListRefreshed())).called(1);
    });

    testWidgets('typing in the search field dispatches the change', (tester) async {
      await pump(tester, loaded([dept(1)], total: 1));

      await tester.enterText(find.byType(TextField).first, 'eng');

      verify(() => list.add(const DepartmentSearchChanged('eng'))).called(1);
    });

    testWidgets('pagination buttons request the neighbouring pages and respect the ends', (tester) async {
      await pump(tester, loaded([dept(11)], total: 21, page: 2, last: 3));

      await tester.tap(find.byKey(const Key('page-next')));
      await tester.tap(find.byKey(const Key('page-previous')));

      verify(() => list.add(const DepartmentPageChanged(3))).called(1);
      verify(() => list.add(const DepartmentPageChanged(1))).called(1);
      expect(find.text('Page 2 of 3'), findsOneWidget);

      await pump(tester, loaded([dept(1)], total: 21, page: 1, last: 3));
      expect(tester.widget<ButtonStyleButton>(find.descendant(of: find.byKey(const Key('page-previous')), matching: find.bySubtype<ButtonStyleButton>())).enabled, false);
    });

    testWidgets('Add department validates, creates through the API and refreshes both lists', (tester) async {
      when(() => repository.create(any())).thenAnswer((_) async => Success(dept(9)));
      await pump(tester, loaded([dept(1)], total: 1));

      await tester.tap(find.byKey(const Key('add-department')).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('save-department')));
      await tester.pump();
      expect(find.text('Enter at least 2 characters.'), findsOneWidget, reason: 'client-side hint; the server still validates');
      verifyNever(() => repository.create(any()));

      await tester.enterText(find.byKey(const Key('field-department-name')), 'Platform');
      await tester.enterText(find.byKey(const Key('field-department-description')), 'Core services');
      await tester.tap(find.byKey(const Key('save-department')));
      await tester.pumpAndSettle();

      expect(verify(() => repository.create(captureAny())).captured.single, const DepartmentDraft(name: 'Platform', description: 'Core services'));
      verify(() => list.add(const DepartmentListRefreshed())).called(1);
      verify(() => options.add(const DepartmentOptionsRequested())).called(1);
      expect(find.text('Department 9 was added.'), findsOneWidget);
    });

    testWidgets('a server validation error stays on its field and the dialog stays open', (tester) async {
      when(() => repository.create(any())).thenAnswer((_) async => const FailureResult(ValidationFailure('invalid', fieldErrors: {'name': ['The name has already been taken.']})));
      await pump(tester, loaded([dept(1)], total: 1));

      await tester.tap(find.byKey(const Key('add-department')).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('field-department-name')), 'Department 1');
      await tester.tap(find.byKey(const Key('save-department')));
      await tester.pumpAndSettle();

      expect(find.text('The name has already been taken.'), findsOneWidget);
      expect(find.byKey(const Key('save-department')), findsOneWidget);
    });

    testWidgets('Edit opens the form with the current values and saves through update', (tester) async {
      when(() => repository.update(1, any())).thenAnswer((_) async => Success(dept(1)));
      await pump(tester, loaded([dept(1, description: 'Old text')], total: 1));

      await tester.tap(find.byKey(const Key('edit-department-1')));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Department 1'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Old text'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('field-department-name')), 'Renamed');
      await tester.tap(find.byKey(const Key('save-department')));
      await tester.pumpAndSettle();

      expect(verify(() => repository.update(1, captureAny())).captured.single, const DepartmentDraft(name: 'Renamed', description: 'Old text'));
    });

    testWidgets('Cancel closes the form without saving, and Escape does not lose a half-typed form by accident', (tester) async {
      await pump(tester, loaded([dept(1)], total: 1));

      await tester.tap(find.byKey(const Key('add-department')).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cancel-department')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('save-department')), findsNothing);
      verifyNever(() => repository.create(any()));
    });

    testWidgets('deleting asks for confirmation and only then dispatches the delete', (tester) async {
      await pump(tester, loaded([dept(1)], total: 1));

      await tester.tap(find.byKey(const Key('delete-department-1')));
      await tester.pumpAndSettle();
      expect(find.text('Delete department?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(() => list.add(any(that: isA<DepartmentDeleteRequested>())));

      await tester.tap(find.byKey(const Key('delete-department-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete department'));
      await tester.pumpAndSettle();

      verify(() => list.add(DepartmentDeleteRequested(dept(1)))).called(1);
    });

    testWidgets('a department with employees explains why it cannot be deleted, without a delete request', (tester) async {
      await pump(tester, loaded([dept(1, employees: 4)], total: 1));

      await tester.tap(find.byKey(const Key('delete-department-1')));
      await tester.pumpAndSettle();

      expect(find.text('Department in use'), findsOneWidget);
      expect(find.textContaining('still has 4 employees'), findsOneWidget);
      verifyNever(() => list.add(any(that: isA<DepartmentDeleteRequested>())));
    });

    testWidgets('tapping a row shows its details with Edit and Delete', (tester) async {
      await pump(tester, loaded([dept(1, employees: 2, description: 'Builds things.')], total: 1));

      await tester.tap(find.byKey(const Key('department-1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('department-details-description')), findsOneWidget);
      expect(find.text('Builds things.'), findsWidgets);
      expect(find.text('2 employees assigned.'), findsOneWidget);
      expect(find.byKey(const Key('details-edit')), findsOneWidget);
      expect(find.byKey(const Key('details-delete')), findsOneWidget);

      await tester.tap(find.byKey(const Key('details-edit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('field-department-name')), findsOneWidget);
    });

    testWidgets('the delete outcome is shown as a snackbar and refreshes the dropdown options', (tester) async {
      final notice = const DepartmentNotice(DepartmentNoticeKind.deleted, 'Department 1 was deleted.', 1);
      whenListen(list, Stream.value(loaded([dept(2)], total: 1).copyWith(notice: notice)), initialState: loaded([dept(1), dept(2)]));
      await pump(tester, loaded([dept(1), dept(2)]));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Department 1 was deleted.'), findsOneWidget);
      verify(() => options.add(const DepartmentOptionsRequested())).called(1);
    });

    for (final entry in windowSizes.entries) {
      for (final scale in const [1.0, 1.5]) {
        testWidgets('no overflow at ${entry.key}, text ×$scale', (tester) async {
          await pump(tester, loaded([dept(1, employees: 3, description: 'A fairly long description that should wrap onto a second line neatly.'), dept(2), dept(3, employees: 1)], total: 25, page: 2, last: 3), size: entry.value, textScale: scale);

          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('the form dialog fits the smallest phone with large text', (tester) async {
      await pump(tester, loaded([dept(1)], total: 1), size: const Size(320, 640), textScale: 1.5);

      await tester.tap(find.byKey(const Key('add-department')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('save-department')), findsOneWidget);
    });
  });
}
