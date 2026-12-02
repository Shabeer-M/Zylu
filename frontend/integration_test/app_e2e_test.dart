import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_card.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_table.dart';
import 'package:zylu_ems/main.dart' as app;

/// End-to-end against a locally running, seeded API (TESTING_STRATEGY §6.7, AC-44, AC-45).
///
///   flutter test integration_test -d DEVICE \
///     --dart-define-from-file=config/dev.android.json \
///     --dart-define=E2E_ADMIN_EMAIL=... --dart-define=E2E_ADMIN_PASSWORD=...
///
/// Credentials come from --dart-define only and are never committed.
const _email = String.fromEnvironment('E2E_ADMIN_EMAIL');
const _password = String.fromEnvironment('E2E_ADMIN_PASSWORD');

Future<void> _settle(WidgetTester tester, {Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  do {
    await tester.pump(const Duration(milliseconds: 200));
  } while (tester.binding.hasScheduledFrame && DateTime.now().isBefore(end));
}

Future<void> _waitFor(WidgetTester tester, Finder finder, {Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) throw TestFailure('Timed out waiting for $finder');
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login → highlighted list → create → edit → delete → logout', (tester) async {
    expect(_email, isNotEmpty, reason: 'Pass --dart-define=E2E_ADMIN_EMAIL/PASSWORD');
    final stamp = DateTime.now().millisecondsSinceEpoch.toString().substring(5);
    final code = 'E2E-$stamp';

    await app.main();
    await _waitFor(tester, find.byKey(const Key('login-email')));

    // Login (FF-01).
    await tester.enterText(find.byKey(const Key('login-email')), _email);
    await tester.enterText(find.byKey(const Key('login-password')), _password);
    await tester.tap(find.byKey(const Key('login-submit')));
    await _waitFor(tester, find.byKey(const Key('employee-search')));

    // The seeded boundary rows: the server decides highlighting (AC-40, BR-8).
    await tester.enterText(find.byKey(const Key('employee-search')), 'BND-CUTOFF');
    await _waitFor(tester, find.text('BND-CUTOFF-MINUS-1D'));
    await _settle(tester);
    bool isEntry(Widget w) => w is EmployeeCard || w is EmployeeTableRow;
    final highlighted = find.ancestor(of: find.text('BND-CUTOFF-MINUS-1D'), matching: find.byWidgetPredicate(isEntry));
    final notHighlighted = find.ancestor(of: find.text('BND-CUTOFF-PLUS-1D'), matching: find.byWidgetPredicate(isEntry));
    expect(find.descendant(of: highlighted, matching: find.text('More than 5 years')), findsOneWidget);
    expect(find.descendant(of: notHighlighted, matching: find.text('More than 5 years')), findsNothing);

    // Create (AC-44).
    await tester.tap(find.byKey(const Key('add-employee')));
    await _waitFor(tester, find.byKey(const Key('field-employee_code')));
    await tester.enterText(find.byKey(const Key('field-employee_code')), code);
    await tester.enterText(find.byKey(const Key('field-first_name')), 'Endto');
    await tester.enterText(find.byKey(const Key('field-last_name')), 'Endtest');
    await tester.enterText(find.byKey(const Key('field-email')), 'e2e.$stamp@example.com');
    await tester.enterText(find.byKey(const Key('field-designation')), 'QA Engineer');
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await _settle(tester);
    await tester.tap(find.text('Engineering').last);
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const Key('field-joining_date')));
    await tester.tap(find.byKey(const Key('field-joining_date')));
    await _settle(tester);
    await tester.tap(find.text('OK'));
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const Key('save-employee')));
    await tester.tap(find.byKey(const Key('save-employee')));
    await _waitFor(tester, find.byKey(const Key('employee-search')));

    // Find it, open the details, edit.
    await tester.enterText(find.byKey(const Key('employee-search')), code);
    await _waitFor(tester, find.text(code));
    await _settle(tester);
    await tester.tap(find.text(code));
    await _waitFor(tester, find.byKey(const Key('edit-employee')));
    await tester.tap(find.byKey(const Key('edit-employee')));
    await _waitFor(tester, find.byKey(const Key('field-designation')));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('field-designation')), 'Senior QA Engineer');
    await tester.ensureVisible(find.byKey(const Key('save-employee')));
    await tester.tap(find.byKey(const Key('save-employee')));
    await _waitFor(tester, find.textContaining('Senior QA Engineer'));

    // Delete with confirmation (FF-10).
    await tester.tap(find.byKey(const Key('delete-employee')));
    await _settle(tester);
    await tester.tap(find.text('Delete permanently'));
    await _waitFor(tester, find.byKey(const Key('employee-search')));
    await _waitFor(tester, find.text('No results found'));

    // Logout: the sidebar/rail button on larger screens, the account menu on phones.
    final signOut = find.byTooltip('Sign out');
    if (signOut.evaluate().isNotEmpty) {
      await tester.tap(signOut.first);
    } else {
      await tester.tap(find.byTooltip('Account'));
      await _settle(tester);
      await tester.tap(find.text('Sign out'));
    }
    await _waitFor(tester, find.byKey(const Key('login-email')));
  });
}
