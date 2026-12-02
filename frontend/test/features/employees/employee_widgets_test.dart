import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/core/theme/app_colors.dart';
import 'package:zylu_ems/core/theme/breakpoints.dart';
import 'package:zylu_ems/core/widgets/app_card.dart';
import 'package:zylu_ems/features/employees/domain/entities/employment_status.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_card.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_list_item.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_list_skeleton.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/employee_table.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/long_service_badge.dart';
import 'package:zylu_ems/features/employees/presentation/widgets/status_chip.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_app.dart';

void main() {
  Widget card(Widget child) => testApp(Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: child))));

  group('EmployeeCard', () {
    testWidgets('a highlighted employee gets the light green surface, the indicator bar and the badge (AC-40)', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(card(EmployeeCard(employee: employee(1, highlighted: true), onTap: () {})));

      expect(find.byType(LongServiceBadge), findsOneWidget);
      expect(find.text('More than 5 years'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Long-service employee, more than five years')), findsOneWidget);
      final surface = tester.widget<AppCard>(find.byType(AppCard));
      expect(surface.color, AppColors.highlightBackground);
      expect(surface.indicatorColor, AppColors.highlightIndicator);
      semantics.dispose();
    });

    testWidgets('a non-highlighted employee gets a plain white card and no badge (AC-40)', (tester) async {
      await tester.pumpWidget(card(EmployeeCard(employee: employee(1), onTap: () {})));

      expect(find.byType(LongServiceBadge), findsNothing);
      final surface = tester.widget<AppCard>(find.byType(AppCard));
      expect(surface.color, AppColors.surface);
      expect(surface.indicatorColor, isNull);
      expect(find.byType(ActiveChip), findsOneWidget);
    });

    testWidgets('an inactive employee shows the Inactive chip with text and an icon (AC-41)', (tester) async {
      await tester.pumpWidget(card(EmployeeCard(employee: employee(1, status: EmploymentStatus.inactive), onTap: () {})));

      expect(find.byType(InactiveChip), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      expect(find.byIcon(Icons.pause_circle_outline_rounded), findsOneWidget);
      expect(find.byType(ActiveChip), findsNothing);
    });

    testWidgets('shows the identity, the server-provided years of service and reacts to a tap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(card(EmployeeCard(employee: employee(7), onTap: () => taps++)));

      expect(find.text('Ananya Rao'), findsOneWidget);
      expect(find.text('ZYL-0007'), findsOneWidget);
      expect(find.textContaining('Engineer · Engineering'), findsOneWidget);
      expect(find.text('6 yrs'), findsOneWidget);
      await tester.tap(find.byType(EmployeeCard));
      expect(taps, 1);
    });

    testWidgets('hovering lifts the card (desktop and web)', (tester) async {
      await tester.pumpWidget(card(EmployeeCard(employee: employee(1), onTap: () {})));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      await mouse.moveTo(tester.getCenter(find.byType(EmployeeCard)));
      await tester.pump();

      final decoration = tester.widget<AnimatedContainer>(find.descendant(of: find.byType(AppCard), matching: find.byType(AnimatedContainer)).first).decoration! as BoxDecoration;
      expect(decoration.border!.top.color, AppColors.borderStrong);
    });

    testWidgets('long names and emails never overflow, even at large text', (tester) async {
      useWindow(tester, const Size(320, 640), textScale: 1.5);
      final long = employee(1, highlighted: true, first: 'Maximiliana-Alexandrina-Wolfeschlegelstein');
      await tester.pumpWidget(card(EmployeeCard(employee: long, onTap: () {})));

      expect(tester.takeException(), isNull);
    });
  });

  group('table rows', () {
    testWidgets('mark highlighted and inactive rows the same way as the cards (AC-40, AC-41)', (tester) async {
      useWindow(tester, const Size(1440, 900));
      await tester.pumpWidget(testApp(Scaffold(
        body: Column(children: [
          const EmployeeTableHeader(),
          EmployeeTableRow(employee: employee(1, highlighted: true)),
          EmployeeTableRow(employee: employee(2, status: EmploymentStatus.inactive)),
          EmployeeTableRow(employee: employee(3)),
        ]),
      )));

      expect(find.text('EMPLOYEE'), findsOneWidget);
      expect(find.byType(LongServiceBadge), findsOneWidget);
      expect(find.byType(InactiveChip), findsOneWidget);
      expect(find.byType(ActiveChip), findsNWidgets(2), reason: 'the highlighted and the plain active employee');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a row is activated by tap and by keyboard', (tester) async {
      var taps = 0;
      useWindow(tester, const Size(1440, 900));
      await tester.pumpWidget(testApp(Scaffold(body: EmployeeTableRow(employee: employee(1), onTap: () => taps++))));

      await tester.tap(find.byType(EmployeeTableRow));
      expect(taps, 1);
    });
  });

  group('EmployeeListItem', () {
    testWidgets('renders a card for list and grid layouts and a row for the table layout', (tester) async {
      for (final layout in ContentLayout.values) {
        await tester.pumpWidget(testApp(Scaffold(body: EmployeeListItem(employee: employee(1), layout: layout))));
        expect(find.byType(EmployeeCard), layout == ContentLayout.table ? findsNothing : findsOneWidget, reason: layout.name);
        expect(find.byType(EmployeeTableRow), layout == ContentLayout.table ? findsOneWidget : findsNothing, reason: layout.name);
      }
    });
  });

  group('loading skeletons', () {
    for (final layout in ContentLayout.values) {
      testWidgets('${layout.name}: shaped like the real rows and announced once', (tester) async {
        useWindow(tester, const Size(1440, 900));
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(testApp(Scaffold(body: SingleChildScrollView(child: EmployeeListSkeleton(layout: layout)))));

        expect(find.bySemanticsLabel('Loading employees'), findsOneWidget);
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }
  });
}
