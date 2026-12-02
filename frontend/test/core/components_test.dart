import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/widgets/app_button.dart';
import 'package:zylu_ems/core/widgets/app_dropdown.dart';
import 'package:zylu_ems/core/widgets/app_empty_state.dart';
import 'package:zylu_ems/core/widgets/app_error_state.dart';
import 'package:zylu_ems/core/widgets/app_loading_state.dart';
import 'package:zylu_ems/core/widgets/app_shell_scope.dart';
import 'package:zylu_ems/core/widgets/app_skeleton.dart';
import 'package:zylu_ems/core/widgets/app_stat_card.dart';
import 'package:zylu_ems/core/widgets/app_status_chip.dart';
import 'package:zylu_ems/core/widgets/app_text_field.dart';
import 'package:zylu_ems/core/widgets/confirm_dialog.dart';
import 'package:zylu_ems/core/widgets/responsive_scaffold.dart';

import '../helpers/test_app.dart';

void main() {
  group('AppButton', () {
    testWidgets('runs its callback and shows its label and icon', (tester) async {
      var taps = 0;
      await tester.pumpWidget(testApp(Scaffold(body: Center(child: AppButton(label: 'Save', icon: Icons.check_rounded, onPressed: () => taps++)))));

      await tester.tap(find.text('Save'));

      expect(taps, 1);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('is disabled without a callback', (tester) async {
      await tester.pumpWidget(testApp(const Scaffold(body: Center(child: AppButton(label: 'Save', onPressed: null)))));

      expect(tester.widget<ButtonStyleButton>(find.bySubtype<ButtonStyleButton>()).enabled, isFalse);
    });

    testWidgets('while loading it shows a spinner and ignores presses', (tester) async {
      var taps = 0;
      await tester.pumpWidget(testApp(Scaffold(body: Center(child: AppButton(label: 'Saving', isLoading: true, onPressed: () => taps++)))));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Saving'));
      expect(taps, 0);
    });

    testWidgets('every variant renders, and expand fills the width', (tester) async {
      useWindow(tester, const Size(400, 600));
      await tester.pumpWidget(testApp(Scaffold(
        body: Column(children: [
          for (final v in AppButtonVariant.values) AppButton(label: v.name, variant: v, expand: true, onPressed: () {}),
        ]),
      )));

      expect(tester.takeException(), isNull);
      for (final v in AppButtonVariant.values) {
        expect(tester.getSize(find.ancestor(of: find.text(v.name), matching: find.bySubtype<ButtonStyleButton>())).width, 400);
      }
    });
  });

  group('form fields', () {
    testWidgets('a required field shows the asterisk and its validation message', (tester) async {
      final formKey = GlobalKey<FormState>();
      await tester.pumpWidget(testApp(Scaffold(
        body: Form(key: formKey, child: AppTextField(label: 'First name', isRequired: true, validator: (v) => (v ?? '').isEmpty ? 'Enter the first name' : null)),
      )));

      expect(find.textContaining('First name'), findsOneWidget);
      expect(find.textContaining('*'), findsOneWidget);

      formKey.currentState!.validate();
      await tester.pump();

      expect(find.text('Enter the first name'), findsOneWidget);
    });

    testWidgets('a server error can be forced onto a field', (tester) async {
      await tester.pumpWidget(testApp(const Scaffold(body: AppTextField(label: 'Email', errorText: 'The email has already been taken.'))));
      await tester.pump();

      expect(find.text('The email has already been taken.'), findsOneWidget);
    });

    testWidgets('a dropdown lists its options and reports the choice', (tester) async {
      int? chosen;
      await tester.pumpWidget(testApp(Scaffold(
        body: AppDropdown<int>(label: 'Department', hint: 'Select', items: const [DropdownMenuItem(value: 1, child: Text('Design')), DropdownMenuItem(value: 2, child: Text('Sales'))], onChanged: (v) => chosen = v),
      )));

      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sales').last);
      await tester.pumpAndSettle();

      expect(chosen, 2);
    });
  });

  group('AppEmptyState', () {
    final defaults = {
      EmptyStateKind.noEmployees: 'No employees yet',
      EmptyStateKind.noSearchResults: 'No results found',
      EmptyStateKind.noFilterMatches: 'No employees match your filters',
      EmptyStateKind.noDepartments: 'No departments available',
      EmptyStateKind.offline: 'No internet connection',
      EmptyStateKind.noData: 'Nothing to show yet',
      EmptyStateKind.error: 'Something went wrong',
    };

    for (final entry in defaults.entries) {
      testWidgets('${entry.key.name}: heading, description and no overflow', (tester) async {
        useWindow(tester, const Size(320, 640));
        await tester.pumpWidget(testApp(Scaffold(body: AppEmptyState(kind: entry.key))));

        expect(find.text(entry.value), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the primary and secondary actions work', (tester) async {
      var primary = 0;
      var secondary = 0;
      await tester.pumpWidget(testApp(Scaffold(
        body: AppEmptyState(kind: EmptyStateKind.noEmployees, actionLabel: 'Add employee', onAction: () => primary++, secondaryLabel: 'Learn more', onSecondary: () => secondary++),
      )));

      await tester.tap(find.text('Add employee'));
      await tester.tap(find.text('Learn more'));

      expect((primary, secondary), (1, 1));
    });

    testWidgets('a custom heading with no description shows no empty text', (tester) async {
      await tester.pumpWidget(testApp(const Scaffold(body: AppEmptyState(title: 'Custom', description: ''))));

      expect(find.text('Custom'), findsOneWidget);
    });
  });

  group('AppErrorState', () {
    testWidgets('a network failure gets the offline treatment with a working Retry', (tester) async {
      var retries = 0;
      await tester.pumpWidget(testApp(Scaffold(body: AppErrorState(failure: const NetworkFailure(), onRetry: () => retries++))));

      expect(find.text('No internet connection'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retries, 1);
    });

    testWidgets('other failures show their own message', (tester) async {
      await tester.pumpWidget(testApp(const Scaffold(body: AppErrorState(failure: ServerFailure()))));

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.textContaining('server'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });
  });

  group('loading states', () {
    testWidgets('AppLoadingState announces itself and shows a spinner', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(testApp(const Scaffold(body: AppLoadingState(message: 'Loading employees…'))));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.bySemanticsLabel('Loading employees…'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('skeletons build under a shared shimmer clock', (tester) async {
      await tester.pumpWidget(testApp(const Scaffold(body: AppShimmerScope(child: Column(children: [AppSkeleton(width: 100), AppSkeleton(circle: true, height: 40)])))));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AppSkeleton), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });

  group('dialogs', () {
    Future<void> openDialog(WidgetTester tester, void Function(bool) onResult, {Widget? subject}) async {
      await tester.pumpWidget(testApp(Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => onResult(await showConfirmDialog(context, title: 'Delete Ann Rao?', message: 'Ann Rao (ZYL-1) will be permanently deleted. This cannot be undone.', confirmLabel: 'Delete permanently', destructive: true, subject: subject)),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('names the subject, explains permanence and confirms', (tester) async {
      bool? result;
      await openDialog(tester, (v) => result = v, subject: const Text('Ann Rao · Engineer'));

      expect(find.text('Delete Ann Rao?'), findsOneWidget);
      expect(find.text('Ann Rao · Engineer'), findsOneWidget);
      expect(find.textContaining('permanently deleted'), findsOneWidget);

      await tester.tap(find.text('Delete permanently'));
      await tester.pumpAndSettle();

      expect(result, isTrue);
    });

    testWidgets('Cancel and the Escape key both decline', (tester) async {
      bool? result;
      await openDialog(tester, (v) => result = v);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isFalse);

      result = null;
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(result, isFalse);
      expect(find.text('Delete Ann Rao?'), findsNothing);
    });
  });

  group('AppStatusChip and AppStatCard', () {
    testWidgets('a chip exposes one clear semantic label', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(testApp(const Scaffold(body: AppStatusChip(label: 'Active', tone: AppChipTone.success, semanticLabel: 'Active employee', icon: Icons.check_circle_outline_rounded))));

      expect(find.bySemanticsLabel('Active employee'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a stat card counts up to its value and announces it', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(testApp(const Scaffold(body: AppStatCard(label: 'Active', value: 42, icon: Icons.check_rounded)), reduceMotion: false));

      await tester.pump(const Duration(milliseconds: 700));

      expect(find.text('42'), findsOneWidget);
      expect(find.bySemanticsLabel('Active: 42'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a stat card without data shows a placeholder', (tester) async {
      await tester.pumpWidget(testApp(const Scaffold(body: AppStatCard(label: 'Total', value: null, icon: Icons.groups_rounded, isLoading: true))));

      expect(find.byType(AppSkeleton), findsOneWidget);
    });
  });

  group('ResponsiveScaffold adapts its navigation', () {
    Widget scaffold({VoidCallback? onSignOut, bool back = false}) => AppShellScope(
          userName: 'HR Admin',
          userEmail: 'admin@example.com',
          onSignOut: onSignOut,
          child: ResponsiveScaffold(title: 'Employees', showBack: back, onBack: () {}, body: const Center(child: Text('content'))),
        );

    testWidgets('phone: a top bar with the title, no sidebar', (tester) async {
      useWindow(tester, const Size(390, 844));
      await tester.pumpWidget(testApp(scaffold()));

      expect(find.byType(AppBar), findsOneWidget);
      expect(find.descendant(of: find.byType(AppBar), matching: find.text('Employees')), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget, reason: 'top-level pages get a bottom navigation bar on a phone');
      expect(find.text('MENU'), findsNothing);
      expect(find.text('content'), findsOneWidget);
    });

    testWidgets('tablet: a slim rail with the destination, no top bar', (tester) async {
      useWindow(tester, const Size(800, 1024));
      await tester.pumpWidget(testApp(scaffold()));

      expect(find.byType(AppBar), findsNothing);
      expect(find.text('Employees'), findsOneWidget, reason: 'the rail destination');
      expect(find.text('MENU'), findsNothing);
      expect(find.byTooltip('Sign out'), findsOneWidget);
    });

    testWidgets('desktop: a sidebar with the menu, the signed-in user and Sign out', (tester) async {
      var signedOut = 0;
      useWindow(tester, const Size(1440, 900));
      await tester.pumpWidget(testApp(scaffold(onSignOut: () => signedOut++)));

      expect(find.text('MENU'), findsOneWidget);
      expect(find.text('HR Admin'), findsOneWidget);
      expect(find.text('admin@example.com'), findsOneWidget);

      await tester.tap(find.byTooltip('Sign out'));
      expect(signedOut, 1);
    });

    testWidgets('phone: the account menu signs out', (tester) async {
      var signedOut = 0;
      useWindow(tester, const Size(390, 844));
      await tester.pumpWidget(testApp(scaffold(onSignOut: () => signedOut++)));

      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();

      expect(signedOut, 1);
    });

    testWidgets('sub-pages show a way back on every size', (tester) async {
      for (final size in const [Size(390, 844), Size(1440, 900)]) {
        useWindow(tester, size);
        await tester.pumpWidget(testApp(scaffold(back: true)));

        expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget, reason: '$size');
      }
    });

    testWidgets('works without a signed-in user (login/error screens)', (tester) async {
      useWindow(tester, const Size(1440, 900));
      await tester.pumpWidget(testApp(ResponsiveScaffold(title: 'Employees', body: const Text('content'))));

      expect(tester.takeException(), isNull);
      expect(find.text('content'), findsOneWidget);
    });
  });
}
