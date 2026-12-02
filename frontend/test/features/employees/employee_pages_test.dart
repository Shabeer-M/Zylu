import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/features/departments/domain/entities/department.dart';
import 'package:zylu_ems/features/departments/presentation/bloc/department_options/department_options_bloc.dart';
import 'package:zylu_ems/features/employees/domain/entities/employment_status.dart';
import 'package:zylu_ems/features/employees/presentation/bloc/employee_detail/employee_detail_bloc.dart';
import 'package:zylu_ems/features/employees/presentation/bloc/employee_form/employee_form_bloc.dart';
import 'package:zylu_ems/features/employees/presentation/pages/employee_detail_page.dart';
import 'package:zylu_ems/features/employees/presentation/pages/employee_form_page.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/long_service_badge.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/status_chip.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_app.dart';

class _FormBloc extends MockBloc<EmployeeFormEvent, EmployeeFormState> implements EmployeeFormBloc {}

class _DetailBloc extends MockBloc<EmployeeDetailEvent, EmployeeDetailState> implements EmployeeDetailBloc {}

class _DepartmentsBloc extends MockBloc<DepartmentOptionsRequested, DepartmentOptionsState> implements DepartmentOptionsBloc {}

void main() {
  setUpAll(() => registerFallbackValue(const EmployeeFormStarted()));

  late _DepartmentsBloc departments;

  setUp(() {
    departments = _DepartmentsBloc();
    when(() => departments.state).thenReturn(const DepartmentOptionsState(status: DepartmentOptionsStatus.success, departments: [Department(id: 1, name: 'Engineering'), Department(id: 3, name: 'Sales')]));
  });

  group('EmployeeFormPage', () {
    late _FormBloc form;

    setUp(() {
      form = _FormBloc();
      when(() => form.isEditing).thenReturn(false);
      when(() => form.state).thenReturn(const EmployeeFormState());
    });

    Future<void> pump(WidgetTester tester, {Size size = const Size(1440, 1200), double textScale = 1}) async {
      useWindow(tester, size, textScale: textScale);
      await tester.pumpWidget(testApp(MultiBlocProvider(
        key: UniqueKey(),
        providers: [BlocProvider<EmployeeFormBloc>.value(value: form), BlocProvider<DepartmentOptionsBloc>.value(value: departments)],
        child: const EmployeeFormPage(),
      )));
      await tester.pump();
    }

    testWidgets('groups the fields into sections and marks the required ones', (tester) async {
      await pump(tester);

      expect(find.text('Personal information'), findsOneWidget);
      expect(find.text('Employment'), findsOneWidget);
      expect(find.text('Add employee'), findsWidgets);
      for (final label in ['First name', 'Last name', 'Email', 'Employee code', 'Designation', 'Department', 'Joining date', 'Status']) {
        expect(find.textContaining(label), findsWidgets, reason: label);
      }
      expect(find.textContaining(' *'), findsWidgets, reason: 'required fields carry an asterisk');
      expect(find.text('Create employee'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('client-side validation mirrors the API and blocks submission (FF-09)', (tester) async {
      await pump(tester);

      await tester.enterText(find.byKey(const Key('field-employee_code')), 'ab');
      await tester.enterText(find.byKey(const Key('field-phone')), 'call me');
      await tester.ensureVisible(find.byKey(const Key('save-employee')));
      await tester.tap(find.byKey(const Key('save-employee')));
      await tester.pump();

      expect(find.text('AB'), findsOneWidget, reason: 'codes are upper-cased as typed');
      expect(find.text('3–20 characters: A–Z, 0–9 and hyphens'), findsOneWidget);
      expect(find.text('Enter the first name'), findsOneWidget);
      expect(find.text('Enter the last name'), findsOneWidget);
      expect(find.text('Enter the email'), findsOneWidget);
      expect(find.text('7–20 digits; + ( ) - and spaces allowed'), findsOneWidget);
      expect(find.text('Enter the designation'), findsOneWidget);
      expect(find.text('Choose a department'), findsOneWidget);
      expect(find.text('Choose the joining date'), findsOneWidget);
      verifyNever(() => form.add(any()));
    });

    testWidgets('server field errors appear on their fields with a summary banner (FF-09)', (tester) async {
      whenListen(
        form,
        Stream.fromIterable([
          const EmployeeFormState(failure: ValidationFailure('Invalid', fieldErrors: {'email': ['The email has already been taken.']}), fieldErrors: {'email': ['The email has already been taken.']}),
        ]),
        initialState: const EmployeeFormState(),
      );
      await pump(tester);
      await tester.pump();

      expect(find.text('The email has already been taken.'), findsOneWidget);
      expect(find.text('Please correct the highlighted fields.'), findsOneWidget);
    });

    testWidgets('submitting shows a loading button and locks the fields', (tester) async {
      when(() => form.state).thenReturn(const EmployeeFormState(status: EmployeeFormStatus.submitting));
      await pump(tester);

      expect(find.descendant(of: find.byKey(const Key('save-employee')), matching: find.byType(CircularProgressIndicator)), findsOneWidget);
      final first = tester.widget<TextField>(find.descendant(of: find.byKey(const Key('field-first_name')), matching: find.byType(TextField)));
      expect(first.enabled, isFalse);
    });

    testWidgets('editing pre-fills every value and says Save changes', (tester) async {
      when(() => form.isEditing).thenReturn(true);
      when(() => form.state).thenReturn(EmployeeFormState(initial: employee(5, highlighted: true)));
      await pump(tester);

      expect(find.text('Edit employee'), findsWidgets);
      expect(find.text('Save changes'), findsOneWidget);
      bool hasValue(String value) => find.byWidgetPredicate((w) => w is EditableText && w.controller.text == value).evaluate().length == 1;
      expect(hasValue('Ananya'), isTrue);
      expect(hasValue('ZYL-0005'), isTrue);
      expect(hasValue('ananya5@example.com'), isTrue);
      expect(find.text('Engineering'), findsOneWidget);
      expect(find.textContaining('Update Ananya Rao'), findsOneWidget);
    });

    testWidgets('a failed load of the edited employee shows the error state with Retry', (tester) async {
      when(() => form.isEditing).thenReturn(true);
      when(() => form.state).thenReturn(const EmployeeFormState(status: EmployeeFormStatus.loadFailure, failure: NetworkFailure()));
      await pump(tester);

      expect(find.text('No internet connection'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      verify(() => form.add(const EmployeeFormStarted())).called(1);
    });

    testWidgets('the status control switches between Active and Inactive', (tester) async {
      await pump(tester);

      await tester.ensureVisible(find.text('Inactive'));
      await tester.tap(find.text('Inactive'));
      await tester.pump();

      final selected = tester.widget<SegmentedButton<EmploymentStatus>>(find.byKey(const Key('field-status'))).selected;
      expect(selected, {EmploymentStatus.inactive});
    });

    for (final entry in windowSizes.entries) {
      testWidgets('no overflow at ${entry.key}, also with large text', (tester) async {
        for (final scale in [1.0, 1.5]) {
          await pump(tester, size: entry.value, textScale: scale);
          expect(tester.takeException(), isNull, reason: 'text ×$scale');
        }
      });
    }
  });

  group('EmployeeDetailPage', () {
    late _DetailBloc detail;

    setUp(() {
      detail = _DetailBloc();
      when(() => detail.state).thenReturn(EmployeeDetailState(status: EmployeeDetailStatus.loaded, employee: employee(7, highlighted: true)));
    });

    Future<void> pump(WidgetTester tester, {Size size = const Size(1440, 1000), double textScale = 1}) async {
      useWindow(tester, size, textScale: textScale);
      await tester.pumpWidget(testApp(BlocProvider<EmployeeDetailBloc>.value(key: UniqueKey(), value: detail, child: const EmployeeDetailPage())));
      await tester.pump();
    }

    testWidgets('shows the profile header, grouped sections and the server-provided facts', (tester) async {
      await pump(tester);

      expect(find.text('Ananya Rao'), findsWidgets);
      expect(find.text('Contact'), findsOneWidget);
      expect(find.text('Employment'), findsOneWidget);
      expect(find.byType(LongServiceBadge), findsOneWidget);
      expect(find.text('Long-service employee'), findsOneWidget);
      expect(find.text('6 completed years'), findsOneWidget);
      expect(find.text('ZYL-0007'), findsOneWidget);
      expect(find.text('Not provided'), findsOneWidget, reason: 'the fixture has no phone');
      expect(find.byType(ActiveChip), findsOneWidget);
    });

    testWidgets('a non-highlighted inactive employee has no long-service banner', (tester) async {
      when(() => detail.state).thenReturn(EmployeeDetailState(status: EmployeeDetailStatus.loaded, employee: employee(8, status: EmploymentStatus.inactive)));
      await pump(tester);

      expect(find.byType(LongServiceBadge), findsNothing);
      expect(find.text('Long-service employee'), findsNothing);
      expect(find.byType(InactiveChip), findsOneWidget);
    });

    testWidgets('loading shows a skeleton; not found and failures have their own states', (tester) async {
      when(() => detail.state).thenReturn(const EmployeeDetailState());
      await pump(tester);
      expect(find.byKey(const Key('edit-employee')), findsNothing);

      when(() => detail.state).thenReturn(const EmployeeDetailState(status: EmployeeDetailStatus.notFound, failure: NotFoundFailure()));
      await pump(tester);
      expect(find.text('Employee not found'), findsOneWidget);

      when(() => detail.state).thenReturn(const EmployeeDetailState(status: EmployeeDetailStatus.failure, failure: ServerFailure()));
      await pump(tester);
      expect(find.text('Something went wrong'), findsOneWidget);
    });

    testWidgets('delete asks for confirmation, names the employee and says it is permanent (FF-10)', (tester) async {
      await pump(tester);

      await tester.tap(find.byKey(const Key('delete-employee')));
      await tester.pumpAndSettle();
      expect(find.text('Delete Ananya Rao?'), findsOneWidget);
      expect(find.textContaining('permanently deleted'), findsOneWidget);
      expect(find.textContaining('Engineer · ZYL-0007'), findsOneWidget, reason: 'the subject panel');

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(() => detail.add(const EmployeeDeleteConfirmed()));

      await tester.tap(find.byKey(const Key('delete-employee')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete permanently'));
      await tester.pumpAndSettle();
      verify(() => detail.add(const EmployeeDeleteConfirmed())).called(1);
    });

    testWidgets('actions are disabled while a delete is running', (tester) async {
      when(() => detail.state).thenReturn(EmployeeDetailState(status: EmployeeDetailStatus.deleting, employee: employee(7)));
      await pump(tester);

      bool enabled(String key) => tester.widget<ButtonStyleButton>(find.descendant(of: find.byKey(Key(key)), matching: find.bySubtype<ButtonStyleButton>())).enabled;
      expect(enabled('edit-employee'), isFalse);
      expect(enabled('delete-employee'), isFalse);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
    });

    for (final entry in windowSizes.entries) {
      testWidgets('no overflow at ${entry.key}, also with large text', (tester) async {
        for (final scale in [1.0, 1.5]) {
          await pump(tester, size: entry.value, textScale: scale);
          expect(tester.takeException(), isNull, reason: 'text ×$scale');
        }
      });
    }
  });
}
