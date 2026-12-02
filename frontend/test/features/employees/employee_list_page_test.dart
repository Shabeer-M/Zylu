import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/features/departments/domain/entities/department.dart';
import 'package:zylu_ems/features/departments/presentation/bloc/department_options/department_options_bloc.dart';
import 'package:zylu_ems/features/employees/domain/entities/employee_query.dart';
import 'package:zylu_ems/features/employees/domain/entities/employee_summary.dart';
import 'package:zylu_ems/features/employees/domain/entities/employment_status.dart';
import 'package:zylu_ems/features/employees/presentation/bloc/employee_list/employee_list_bloc.dart';
import 'package:zylu_ems/features/employees/presentation/bloc/employee_summary/employee_summary_bloc.dart';
import 'package:zylu_ems/features/employees/presentation/pages/employee_list_page.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_card.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_list_skeleton.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_table.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_app.dart';

class _ListBloc extends MockBloc<EmployeeListEvent, EmployeeListState> implements EmployeeListBloc {}

class _DepartmentsBloc extends MockBloc<DepartmentOptionsRequested, DepartmentOptionsState> implements DepartmentOptionsBloc {}

class _SummaryBloc extends MockBloc<EmployeeSummaryRequested, EmployeeSummaryState> implements EmployeeSummaryBloc {}

void main() {
  setUpAll(() {
    registerFallbackValue(const EmployeeListStarted());
    registerFallbackValue(const EmployeeSummaryRequested());
  });

  late _ListBloc listBloc;
  late _DepartmentsBloc departmentsBloc;
  late _SummaryBloc summaryBloc;

  setUp(() {
    listBloc = _ListBloc();
    departmentsBloc = _DepartmentsBloc();
    summaryBloc = _SummaryBloc();
    when(() => departmentsBloc.state).thenReturn(const DepartmentOptionsState(status: DepartmentOptionsStatus.success, departments: [Department(id: 1, name: 'Engineering'), Department(id: 2, name: 'Sales')]));
    when(() => summaryBloc.state).thenReturn(const EmployeeSummaryState(status: EmployeeSummaryStatus.loaded, summary: EmployeeSummary(total: 68, active: 54, inactive: 14, longService: 34)));
  });

  Future<void> pump(WidgetTester tester, EmployeeListState state, {Size size = const Size(1440, 900), double textScale = 1}) async {
    useWindow(tester, size, textScale: textScale);
    when(() => listBloc.state).thenReturn(state);
    await tester.pumpWidget(testApp(MultiBlocProvider(
      key: UniqueKey(),
      providers: [
        BlocProvider<EmployeeListBloc>.value(value: listBloc),
        BlocProvider<DepartmentOptionsBloc>.value(value: departmentsBloc),
        BlocProvider<EmployeeSummaryBloc>.value(value: summaryBloc),
      ],
      child: const EmployeeListPage(),
    )));
    await tester.pump();
  }

  final loaded = EmployeeListState(
    status: EmployeeListStatus.success,
    items: [for (var i = 1; i <= 6; i++) employee(i, highlighted: i.isOdd, status: i == 4 ? EmploymentStatus.inactive : EmploymentStatus.active)],
    meta: page(const [], last: 2).meta,
  );

  group('states', () {
    testWidgets('loading: skeleton placeholders, no spinner flash', (tester) async {
      await pump(tester, const EmployeeListState(status: EmployeeListStatus.loading));

      expect(find.byType(EmployeeListSkeleton), findsOneWidget);
      expect(find.byType(EmployeeCard), findsNothing);
    });

    testWidgets('success: header, summary figures, filters and the rows', (tester) async {
      await pump(tester, loaded);

      expect(find.text('Employees'), findsWidgets);
      expect(find.text('Manage your team, roles and long-service status.'), findsOneWidget);
      expect(find.text('68'), findsOneWidget);
      expect(find.text('54'), findsOneWidget);
      expect(find.text('Showing 6 of 40 employees'), findsOneWidget);
      expect(find.byType(EmployeeTableRow), findsNWidgets(6));
    });

    testWidgets('refreshing keeps the old rows visible with an Updating… note', (tester) async {
      await pump(tester, EmployeeListState(status: EmployeeListStatus.loading, items: loaded.items, query: const EmployeeQuery(search: 'rao')));

      expect(find.text('Updating…'), findsOneWidget);
      expect(find.byType(EmployeeTableRow), findsNWidgets(6));
      expect(find.byType(EmployeeListSkeleton), findsNothing);
    });

    testWidgets('no employees at all: an inviting empty state with Add employee (AC-43)', (tester) async {
      await pump(tester, const EmployeeListState(status: EmployeeListStatus.empty));

      expect(find.text('No employees yet'), findsOneWidget);
      expect(find.text('Add employee'), findsWidgets);
    });

    testWidgets('a search with no matches offers to clear the search', (tester) async {
      await pump(tester, const EmployeeListState(status: EmployeeListStatus.empty, query: EmployeeQuery(search: 'zzz')));

      expect(find.text('No results found'), findsOneWidget);
      await tester.tap(find.text('Clear search'));
      verify(() => listBloc.add(const EmployeeSearchChanged(''))).called(1);
    });

    testWidgets('filters with no matches offer to clear the filters (AC-43)', (tester) async {
      await pump(tester, const EmployeeListState(status: EmployeeListStatus.empty, query: EmployeeQuery(highlightedOnly: true)));

      expect(find.text('No employees match your filters'), findsOneWidget);
      await tester.tap(find.text('Clear filters').last);
      verify(() => listBloc.add(const EmployeeFiltersCleared())).called(1);
    });

    testWidgets('a connection failure gets the offline state and Retry refreshes both BLoCs (AC-43)', (tester) async {
      await pump(tester, const EmployeeListState(status: EmployeeListStatus.failure, failure: NetworkFailure()));

      expect(find.text('No internet connection'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      verify(() => listBloc.add(const EmployeeListRefreshed())).called(1);
      verify(() => summaryBloc.add(const EmployeeSummaryRequested())).called(1);
    });

    testWidgets('a server failure shows its message with Retry', (tester) async {
      await pump(tester, const EmployeeListState(status: EmployeeListStatus.failure, failure: ServerFailure()));

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('pagination: Load more fallback, loading more, and a load-more failure that keeps the rows', (tester) async {
      await pump(tester, loaded);
      expect(find.byKey(const Key('load-more')), findsOneWidget);
      await tester.tap(find.byKey(const Key('load-more')));
      verify(() => listBloc.add(const EmployeeNextPageRequested())).called(1);

      final semantics = tester.ensureSemantics();
      await pump(tester, EmployeeListState(status: EmployeeListStatus.success, items: loaded.items, meta: loaded.meta, isLoadingMore: true));
      expect(find.bySemanticsLabel('Loading more employees'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      semantics.dispose();

      await pump(tester, EmployeeListState(status: EmployeeListStatus.success, items: loaded.items, meta: loaded.meta, loadMoreFailure: const NetworkFailure()));
      expect(find.byType(EmployeeTableRow), findsNWidgets(6));
      expect(find.textContaining('Cannot reach the server'), findsOneWidget);
    });

    testWidgets('the end of the list shows the total', (tester) async {
      await pump(tester, EmployeeListState(status: EmployeeListStatus.success, items: loaded.items, meta: page(const [], last: 1).meta));

      expect(find.text('20 employees'), findsOneWidget);
    });
  });

  group('responsive layouts (FF-13, AC-46)', () {
    testWidgets('phone: cards, a top bar, a Filters button, a floating Add button', (tester) async {
      await pump(tester, loaded, size: const Size(390, 844));

      expect(find.byType(AppBar), findsOneWidget);
      expect(find.byType(EmployeeCard), findsWidgets);
      expect(find.byType(EmployeeTableRow), findsNothing);
      expect(find.byKey(const Key('filter-open')), findsOneWidget);
      expect(find.byKey(const Key('filter-status')), findsNothing, reason: 'filters live in the bottom sheet on phones');
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.text('MENU'), findsNothing);
    });

    testWidgets('tablet: a grid of cards, a rail, inline filters', (tester) async {
      await pump(tester, loaded, size: const Size(800, 1024));

      expect(find.byType(EmployeeCard), findsWidgets);
      expect(find.byType(EmployeeTableRow), findsNothing);
      expect(find.byKey(const Key('filter-status')), findsOneWidget);
      expect(find.byKey(const Key('filter-open')), findsNothing);
      final first = tester.getTopLeft(find.byKey(const ValueKey('employee-card-1'))).dy;
      final second = tester.getTopLeft(find.byKey(const ValueKey('employee-card-2'))).dy;
      expect(second, first, reason: 'two columns: the first two cards share a row');
    });

    testWidgets('desktop: sidebar, header actions and a table', (tester) async {
      await pump(tester, loaded, size: const Size(1440, 900));

      expect(find.text('MENU'), findsOneWidget);
      expect(find.byType(EmployeeTableHeader), findsOneWidget);
      expect(find.byType(EmployeeTableRow), findsWidgets);
      expect(find.byKey(const Key('add-employee')), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byKey(const Key('filter-status')), findsOneWidget);
    });

    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.5]) {
        testWidgets('no overflow at ${entry.key}, text ×$scale', (tester) async {
          await pump(tester, loaded, size: entry.value, textScale: scale);
          await tester.pump(const Duration(milliseconds: 600));

          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('empty and error states fit the smallest phone', (tester) async {
      for (final state in [
        const EmployeeListState(status: EmployeeListStatus.empty),
        const EmployeeListState(status: EmployeeListStatus.failure, failure: NetworkFailure()),
        const EmployeeListState(status: EmployeeListStatus.loading),
      ]) {
        await pump(tester, state, size: const Size(320, 640));
        expect(tester.takeException(), isNull, reason: state.status.name);
      }
    });
  });

  group('interactions', () {
    testWidgets('typing in search dispatches the change', (tester) async {
      await pump(tester, loaded);

      await tester.enterText(find.descendant(of: find.byKey(const Key('employee-search')), matching: find.byType(TextField)), 'rao');

      verify(() => listBloc.add(const EmployeeSearchChanged('rao'))).called(1);
    });

    testWidgets('the long-service chip toggles the highlighted filter', (tester) async {
      await pump(tester, loaded);

      await tester.tap(find.byKey(const Key('filter-highlighted')));

      verify(() => listBloc.add(const EmployeeFiltersChanged(status: null, departmentId: null, highlightedOnly: true, sort: EmployeeSort.name))).called(1);
    });

    testWidgets('on a phone the Filters sheet applies the chosen filters', (tester) async {
      await pump(tester, loaded, size: const Size(390, 844));

      await tester.tap(find.byKey(const Key('filter-open')));
      await tester.pumpAndSettle();
      expect(find.text('Filters'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sheet-highlighted')));
      await tester.tap(find.byKey(const Key('sheet-apply')));
      await tester.pumpAndSettle();

      verify(() => listBloc.add(const EmployeeFiltersChanged(status: null, departmentId: null, highlightedOnly: true, sort: EmployeeSort.name))).called(1);
    });

    testWidgets('active filters show as removable chips on a phone', (tester) async {
      await pump(tester, EmployeeListState(status: EmployeeListStatus.success, items: loaded.items, meta: loaded.meta, query: const EmployeeQuery(status: EmploymentStatus.active, departmentId: 2, highlightedOnly: true)), size: const Size(390, 844));

      expect(find.byType(InputChip), findsNWidgets(3));
      expect(find.text('Sales'), findsOneWidget);
    });

    testWidgets('the Refresh button reloads the list and the summary', (tester) async {
      await pump(tester, loaded);

      await tester.tap(find.byKey(const Key('refresh')));

      verify(() => listBloc.add(const EmployeeListRefreshed())).called(1);
      verify(() => summaryBloc.add(const EmployeeSummaryRequested())).called(1);
    });
  });
}
