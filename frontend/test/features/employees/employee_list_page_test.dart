import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/theme/app_theme.dart';
import 'package:zylu_ems/features/auth/domain/entities/auth_user.dart';
import 'package:zylu_ems/features/auth/presentation/bloc/auth/auth_bloc.dart';
import 'package:zylu_ems/features/departments/domain/entities/department.dart';
import 'package:zylu_ems/features/departments/presentation/bloc/department_options/department_options_bloc.dart';
import 'package:zylu_ems/features/employees/domain/entities/employee_query.dart';
import 'package:zylu_ems/features/employees/presentation/bloc/employee_list/employee_list_bloc.dart';
import 'package:zylu_ems/features/employees/presentation/pages/employee_list_page.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_card.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_table.dart';

import '../../helpers/fixtures.dart';

class _ListBloc extends MockBloc<EmployeeListEvent, EmployeeListState> implements EmployeeListBloc {}

class _DepartmentsBloc extends MockBloc<DepartmentOptionsRequested, DepartmentOptionsState> implements DepartmentOptionsBloc {}

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

void main() {
  late _ListBloc listBloc;
  late _DepartmentsBloc departmentsBloc;
  late _AuthBloc authBloc;

  setUp(() {
    listBloc = _ListBloc();
    departmentsBloc = _DepartmentsBloc();
    authBloc = _AuthBloc();
    when(() => departmentsBloc.state)
        .thenReturn(const DepartmentOptionsState(status: DepartmentOptionsStatus.success, departments: [Department(id: 1, name: 'Engineering')]));
    when(() => authBloc.state).thenReturn(const Authenticated(AuthUser(id: 1, name: 'HR Admin', email: 'admin@example.com')));
  });

  Future<void> pump(WidgetTester tester, EmployeeListState state, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    when(() => listBloc.state).thenReturn(state);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: MultiBlocProvider(providers: [
        BlocProvider<EmployeeListBloc>.value(value: listBloc),
        BlocProvider<DepartmentOptionsBloc>.value(value: departmentsBloc),
        BlocProvider<AuthBloc>.value(value: authBloc),
      ], child: const EmployeeListPage()),
    ));
    await tester.pump();
  }

  final loaded = EmployeeListState(
    status: EmployeeListStatus.success,
    items: [for (var i = 1; i <= 2; i++) employee(i, highlighted: i.isOdd)],
    meta: page(const [], last: 2).meta,
  );

  testWidgets('loading state', (tester) async {
    await pump(tester, const EmployeeListState(status: EmployeeListStatus.loading));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('empty state with filters offers to clear them (AC-43)', (tester) async {
    await pump(tester, const EmployeeListState(status: EmployeeListStatus.empty, query: EmployeeQuery(highlightedOnly: true)));
    expect(find.text('No employees match your filters'), findsOneWidget);
  });

  testWidgets('error state offers retry', (tester) async {
    await pump(tester, const EmployeeListState(status: EmployeeListStatus.failure, failure: NetworkFailure()));
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    verify(() => listBloc.add(const EmployeeListRefreshed())).called(1);
  });

  for (final (name, size, expectTable) in [
    ('phone 390×844', const Size(390, 844), false),
    ('tablet 800×1024', const Size(800, 1024), false),
    ('desktop 1440×900', const Size(1440, 900), true),
  ]) {
    testWidgets('responsive layout without overflow: $name (AC-46)', (tester) async {
      await pump(tester, loaded, size: size);

      expect(tester.takeException(), isNull);
      expect(find.byType(EmployeeTable), expectTable ? findsOneWidget : findsNothing);
      if (!expectTable) expect(find.byType(EmployeeCard), findsWidgets);
      expect(find.byKey(const Key('load-more')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
