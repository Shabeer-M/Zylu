import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/core/theme/app_theme.dart';
import 'package:zylu_ems/features/employees/domain/entities/employment_status.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_card.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_table.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/long_service_badge.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/status_chip.dart';

import '../../helpers/fixtures.dart';

Widget _wrap(Widget child) => MaterialApp(theme: AppTheme.light(), home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  testWidgets('a highlighted employee gets the green treatment and the badge (AC-40)', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_wrap(EmployeeCard(employee: employee(1, highlighted: true), onTap: () {})));

    expect(find.byType(LongServiceBadge), findsOneWidget);
    expect(find.text('More than 5 years'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Long-service employee, more than five years')), findsOneWidget);
    final card = tester.widget<Card>(find.byType(Card));
    expect(card.color, const Color(0xFFE6F4EA));
    semantics.dispose();
  });

  testWidgets('a non-highlighted employee gets neither (AC-40)', (tester) async {
    await tester.pumpWidget(_wrap(EmployeeCard(employee: employee(1))));

    expect(find.byType(LongServiceBadge), findsNothing);
    expect(tester.widget<Card>(find.byType(Card)).color, isNull);
  });

  testWidgets('an inactive employee shows the Inactive chip (AC-41)', (tester) async {
    await tester.pumpWidget(_wrap(EmployeeCard(employee: employee(1, status: EmploymentStatus.inactive))));

    expect(find.byType(InactiveChip), findsOneWidget);
    expect(find.text('Inactive'), findsOneWidget);
    expect(find.byIcon(Icons.pause_circle_outline), findsOneWidget);
  });

  testWidgets('the table marks highlighted and inactive rows the same way', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(EmployeeTable(
      employees: [employee(1, highlighted: true), employee(2, status: EmploymentStatus.inactive), employee(3)],
      onTap: (_) {},
    )));

    expect(find.byType(LongServiceBadge), findsOneWidget);
    expect(find.byType(InactiveChip), findsOneWidget);
  });
}
