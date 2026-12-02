import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/theme/app_theme.dart';
import 'package:zylu_ems/features/departments/domain/entities/department.dart';
import 'package:zylu_ems/features/departments/presentation/bloc/department_options/department_options_bloc.dart';
import 'package:zylu_ems/features/employees/presentation/bloc/employee_detail/employee_detail_bloc.dart';
import 'package:zylu_ems/features/employees/presentation/bloc/employee_form/employee_form_bloc.dart';
import 'package:zylu_ems/features/employees/presentation/pages/employee_detail_page.dart';
import 'package:zylu_ems/features/employees/presentation/pages/employee_form_page.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/long_service_badge.dart';

import '../../helpers/fixtures.dart';

class _FormBloc extends MockBloc<EmployeeFormEvent, EmployeeFormState> implements EmployeeFormBloc {}

class _DetailBloc extends MockBloc<EmployeeDetailEvent, EmployeeDetailState> implements EmployeeDetailBloc {}

class _DepartmentsBloc extends MockBloc<DepartmentOptionsRequested, DepartmentOptionsState> implements DepartmentOptionsBloc {}

void main() {
  setUpAll(() => registerFallbackValue(const EmployeeFormStarted()));

  late _DepartmentsBloc departments;

  setUp(() {
    departments = _DepartmentsBloc();
    when(() => departments.state)
        .thenReturn(const DepartmentOptionsState(status: DepartmentOptionsStatus.success, departments: [Department(id: 3, name: 'Engineering')]));
  });

  group('EmployeeFormPage', () {
    late _FormBloc form;

    setUp(() {
      form = _FormBloc();
      when(() => form.isEditing).thenReturn(false);
    });

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: MultiBlocProvider(providers: [
          BlocProvider<EmployeeFormBloc>.value(value: form),
          BlocProvider<DepartmentOptionsBloc>.value(value: departments),
        ], child: const EmployeeFormPage()),
      ));
    }

    testWidgets('client-side validation mirrors the API and blocks submission', (tester) async {
      when(() => form.state).thenReturn(const EmployeeFormState());
      await pump(tester);

      await tester.enterText(find.byKey(const Key('field-employee_code')), 'ab');
      await tester.enterText(find.byKey(const Key('field-phone')), 'call me');
      await tester.tap(find.byKey(const Key('save-employee')));
      await tester.pump();

      expect(find.text('AB'), findsOneWidget, reason: 'Codes are upper-cased as typed.');
      expect(find.text('3–20 characters: A–Z, 0–9 and hyphens'), findsOneWidget);
      expect(find.text('Enter the first name'), findsOneWidget);
      expect(find.text('Enter the email'), findsOneWidget);
      expect(find.text('7–20 digits; + ( ) - and spaces allowed'), findsOneWidget);
      expect(find.text('Choose a department'), findsOneWidget);
      expect(find.text('Choose the joining date'), findsOneWidget);
      verifyNever(() => form.add(any()));
    });

    testWidgets('server field errors are shown on their fields (FF-09)', (tester) async {
      when(() => form.state).thenReturn(const EmployeeFormState());
      whenListen(
        form,
        Stream.fromIterable([
          const EmployeeFormState(
            failure: ValidationFailure('Invalid', fieldErrors: {'email': ['The email has already been taken.']}),
            fieldErrors: {'email': ['The email has already been taken.']},
          ),
        ]),
        initialState: const EmployeeFormState(),
      );
      await pump(tester);
      await tester.pump();

      expect(find.text('The email has already been taken.'), findsOneWidget);
      expect(find.text('Please correct the highlighted fields.'), findsOneWidget);
    });
  });

  group('EmployeeDetailPage', () {
    late _DetailBloc detail;

    setUp(() {
      detail = _DetailBloc();
      when(() => detail.state).thenReturn(EmployeeDetailState(status: EmployeeDetailStatus.loaded, employee: employee(7, highlighted: true)));
    });

    Future<void> pump(WidgetTester tester) => tester.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          home: BlocProvider<EmployeeDetailBloc>.value(value: detail, child: const EmployeeDetailPage()),
        ));

    testWidgets('shows the server-provided facts and the badge', (tester) async {
      await pump(tester);

      expect(find.byType(LongServiceBadge), findsOneWidget);
      expect(find.text('6 completed years'), findsOneWidget);
      expect(find.text('ZYL-0007'), findsOneWidget);
    });

    testWidgets('delete asks for confirmation naming the employee; cancel does nothing (FF-10)', (tester) async {
      await pump(tester);

      await tester.tap(find.byKey(const Key('delete-employee')));
      await tester.pumpAndSettle();
      expect(find.text('Delete Ananya Rao?'), findsOneWidget);
      expect(find.textContaining('permanently deleted'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(() => detail.add(const EmployeeDeleteConfirmed()));

      await tester.tap(find.byKey(const Key('delete-employee')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete permanently'));
      await tester.pumpAndSettle();
      verify(() => detail.add(const EmployeeDeleteConfirmed())).called(1);
    });
  });
}
