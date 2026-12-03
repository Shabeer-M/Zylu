import 'package:bloc_test/bloc_test.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/error/result.dart';
import 'package:zylu_ems/core/network/api_error_mapper.dart';
import 'package:zylu_ems/core/theme/app_theme.dart';
import 'package:zylu_ems/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:zylu_ems/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:zylu_ems/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:zylu_ems/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:zylu_ems/features/dashboard/domain/usecases/get_dashboard_summary.dart';
import 'package:zylu_ems/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:zylu_ems/features/dashboard/presentation/pages/dashboard_page.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_app.dart';

class _Dio extends Mock implements Dio {}

class _Repository extends Mock implements DashboardRepository {}

class _DashboardBloc extends MockBloc<DashboardRequested, DashboardState> implements DashboardBloc {}

Map<String, dynamic> _body({int recent = 2}) => {
      'data': {
        'employees': {'total': 68, 'active': 54, 'inactive': 14, 'long_service': 34},
        'departments': {'total': 8},
        'recent_employees': [for (var i = 1; i <= recent; i++) employeeJson(i, highlighted: false)],
      },
      'meta': {'as_of': '2026-12-01'},
    };

DashboardSummary _summary({List<int> recent = const [1, 2]}) => DashboardSummary(
      totalEmployees: 68,
      activeEmployees: 54,
      inactiveEmployees: 14,
      longServiceEmployees: 34,
      totalDepartments: 8,
      recentEmployees: [for (final id in recent) employee(id, first: 'Person$id')],
      asOf: '2026-12-01',
    );

void main() {
  group('DashboardRemoteDataSource', () {
    late _Dio dio;
    late DashboardRemoteDataSource remote;

    setUp(() {
      dio = _Dio();
      remote = DashboardRemoteDataSource(dio, const ApiErrorMapper());
    });

    test('maps GET /dashboard/summary: every figure is the API value, nothing is derived', () async {
      when(() => dio.get<Map<String, dynamic>>('dashboard/summary')).thenAnswer((_) async => Response(requestOptions: RequestOptions(path: ''), data: _body()));

      final summary = await remote.fetch();

      expect((summary.totalEmployees, summary.activeEmployees, summary.inactiveEmployees, summary.longServiceEmployees, summary.totalDepartments), (68, 54, 14, 34, 8));
      expect(summary.asOf, '2026-12-01');
      expect(summary.recentEmployees, hasLength(2));
      expect(summary.recentEmployees.first.isHighlighted, false, reason: 'copied as served');
      verify(() => dio.get<Map<String, dynamic>>('dashboard/summary')).called(1);
    });

    test('a malformed body becomes a server failure instead of crashing', () async {
      when(() => dio.get<Map<String, dynamic>>('dashboard/summary')).thenAnswer((_) async => Response(requestOptions: RequestOptions(path: ''), data: {'data': 'nope'}));

      final result = await DashboardRepositoryImpl(remote).getSummary();

      expect(result, isA<FailureResult<DashboardSummary>>());
    });

    test('a 401 is reported as an unauthorized failure', () async {
      final options = RequestOptions(path: 'dashboard/summary');
      when(() => dio.get<Map<String, dynamic>>('dashboard/summary')).thenThrow(DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: options, statusCode: 401, data: {'message': 'Unauthenticated.', 'code': 'UNAUTHENTICATED'}),
      ));

      final result = await DashboardRepositoryImpl(remote).getSummary();

      expect((result as FailureResult).failure, isA<UnauthorizedFailure>());
    });
  });

  group('DashboardBloc', () {
    late _Repository repository;

    setUp(() => repository = _Repository());

    blocTest<DashboardBloc, DashboardState>(
      'loads the summary',
      build: () {
        when(() => repository.getSummary()).thenAnswer((_) async => Success(_summary()));
        return DashboardBloc(GetDashboardSummary(repository));
      },
      act: (bloc) => bloc.add(const DashboardRequested()),
      expect: () => [const DashboardState(), DashboardState(status: DashboardStatus.loaded, summary: _summary())],
    );

    blocTest<DashboardBloc, DashboardState>(
      'a failed first load reports the failure',
      build: () {
        when(() => repository.getSummary()).thenAnswer((_) async => const FailureResult(NetworkFailure()));
        return DashboardBloc(GetDashboardSummary(repository));
      },
      act: (bloc) => bloc.add(const DashboardRequested()),
      expect: () => [const DashboardState(), const DashboardState(status: DashboardStatus.failure, failure: NetworkFailure())],
    );

    blocTest<DashboardBloc, DashboardState>(
      'a failed refresh keeps showing the last figures',
      build: () {
        var calls = 0;
        when(() => repository.getSummary()).thenAnswer((_) async => ++calls == 1 ? Success(_summary()) : const FailureResult(NetworkFailure()));
        return DashboardBloc(GetDashboardSummary(repository));
      },
      act: (bloc) async {
        bloc.add(const DashboardRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const DashboardRequested());
      },
      expect: () => [
        const DashboardState(),
        DashboardState(status: DashboardStatus.loaded, summary: _summary()),
        DashboardState(status: DashboardStatus.failure, summary: _summary(), failure: const NetworkFailure()),
      ],
    );
  });

  group('DashboardPage', () {
    late _DashboardBloc bloc;

    setUp(() => bloc = _DashboardBloc());

    Future<GoRouter> pump(WidgetTester tester, DashboardState state, {Size size = const Size(1440, 900), double textScale = 1}) async {
      useWindow(tester, size, textScale: textScale);
      when(() => bloc.state).thenReturn(state);
      final router = GoRouter(initialLocation: '/dashboard', routes: [
        GoRoute(path: '/dashboard', builder: (_, _) => BlocProvider<DashboardBloc>.value(value: bloc, child: const DashboardPage())),
        GoRoute(path: '/employees', builder: (_, _) => const Text('EMPLOYEES PAGE')),
        GoRoute(path: '/employees/new', builder: (_, _) => const Text('NEW EMPLOYEE PAGE')),
        GoRoute(path: '/employees/:id', builder: (_, s) => Text('EMPLOYEE ${s.pathParameters['id']}')),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      return router;
    }

    testWidgets('shows every headline figure exactly as the API served it', (tester) async {
      await pump(tester, DashboardState(status: DashboardStatus.loaded, summary: _summary()));

      for (final (key, value) in const [('dash-total', '68'), ('dash-active', '54'), ('dash-inactive', '14'), ('dash-departments', '8'), ('dash-long-service', '34')]) {
        expect(find.descendant(of: find.byKey(Key(key)), matching: find.text(value)), findsOneWidget, reason: key);
      }
      expect(find.text('Recently joined'), findsOneWidget);
      expect(find.text('Person1 Rao'), findsOneWidget);
      expect(find.textContaining('1 Dec 2026'), findsOneWidget, reason: 'the API business date');
    });

    testWidgets('the long-service figure is the API number, never counted from the recent list', (tester) async {
      // Two recent employees are highlighted, yet the backend says 34: the page shows 34.
      final summary = DashboardSummary(
        totalEmployees: 10, activeEmployees: 9, inactiveEmployees: 1, longServiceEmployees: 34, totalDepartments: 2,
        recentEmployees: [employee(1, highlighted: true), employee(2, highlighted: true)], asOf: '2026-12-01',
      );
      await pump(tester, DashboardState(status: DashboardStatus.loaded, summary: summary));

      expect(find.descendant(of: find.byKey(const Key('dash-long-service')), matching: find.text('34')), findsOneWidget);
    });

    testWidgets('loading shows placeholders, not zeros', (tester) async {
      await pump(tester, const DashboardState());

      expect(find.bySemanticsLabel('Total employees: loading'), findsOneWidget);
      expect(find.text('0'), findsNothing);
    });

    testWidgets('a failed first load shows the error state with a working retry', (tester) async {
      await pump(tester, const DashboardState(status: DashboardStatus.failure, failure: NetworkFailure()));

      expect(find.textContaining('Cannot reach the server'), findsWidgets);
      await tester.tap(find.text('Retry'));
      verify(() => bloc.add(const DashboardRequested())).called(1);
    });

    testWidgets('a failed refresh keeps the figures and says so', (tester) async {
      await pump(tester, DashboardState(status: DashboardStatus.failure, summary: _summary(), failure: const NetworkFailure()));

      expect(find.textContaining('Showing the last figures'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('dash-total')), matching: find.text('68')), findsOneWidget);
    });

    testWidgets('no recent employees shows an empty state with an Add action', (tester) async {
      await pump(tester, DashboardState(status: DashboardStatus.loaded, summary: _summary(recent: const [])));

      expect(find.textContaining('No employees'), findsWidgets);
      expect(find.text('Add employee'), findsWidgets);
    });

    testWidgets('tapping a recent employee opens that employee', (tester) async {
      await pump(tester, DashboardState(status: DashboardStatus.loaded, summary: _summary()));

      await tester.tap(find.byKey(const ValueKey('recent-2')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('EMPLOYEE 2'), findsOneWidget);
    });

    testWidgets('Add employee opens the form', (tester) async {
      await pump(tester, DashboardState(status: DashboardStatus.loaded, summary: _summary()));

      await tester.tap(find.byKey(const Key('dashboard-add-employee')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('NEW EMPLOYEE PAGE'), findsOneWidget);
    });

    testWidgets('the refresh button asks the bloc to reload', (tester) async {
      await pump(tester, DashboardState(status: DashboardStatus.loaded, summary: _summary()));

      await tester.tap(find.byTooltip('Refresh'));

      verify(() => bloc.add(const DashboardRequested())).called(1);
    });

    for (final entry in windowSizes.entries) {
      for (final scale in const [1.0, 1.5]) {
        testWidgets('no overflow at ${entry.key}, text ×$scale', (tester) async {
          await pump(tester, DashboardState(status: DashboardStatus.loaded, summary: _summary(recent: const [1, 2, 3, 4, 5])), size: entry.value, textScale: scale);

          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('dash-total')), findsOneWidget);
        });
      }
    }

    testWidgets('loading and error states also fit the smallest phone', (tester) async {
      await pump(tester, const DashboardState(), size: const Size(320, 640), textScale: 1.5);
      expect(tester.takeException(), isNull);

      await pump(tester, const DashboardState(status: DashboardStatus.failure, failure: NetworkFailure()), size: const Size(320, 640), textScale: 1.5);
      expect(tester.takeException(), isNull);
    });
  });
}
