import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zylu_ems/core/theme/app_theme.dart';
import 'package:zylu_ems/core/widgets/app_shell_scope.dart';
import 'package:zylu_ems/core/widgets/responsive_scaffold.dart';
import 'package:zylu_ems/features/api_docs/presentation/pages/api_docs_page.dart';
import 'package:zylu_ems/features/auth/presentation/pages/profile_page.dart';

import '../helpers/test_app.dart';

void main() {
  Widget signedIn(Widget child, {VoidCallback? onSignOut}) => AppShellScope(userName: 'HR Admin', userEmail: 'admin@example.com', onSignOut: onSignOut, child: child);

  group('ProfilePage', () {
    testWidgets('shows the administrator, their role and the environment, and nothing secret', (tester) async {
      useWindow(tester, const Size(1440, 900));
      await tester.pumpWidget(testApp(signedIn(const ProfilePage(environment: 'dev', apiHost: 'localhost'))));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byKey(const Key('profile-name')), findsOneWidget);
      expect(find.text('HR Admin'), findsWidgets);
      expect(find.text('admin@example.com'), findsWidgets);
      expect(find.text('Administrator'), findsOneWidget);
      expect(find.text('Development'), findsOneWidget);
      expect(find.text('localhost'), findsOneWidget);
      for (final secret in ['password', 'token', 'Bearer']) {
        expect(find.textContaining(secret, findRichText: true), findsNothing, reason: 'the profile must never show $secret');
      }
    });

    testWidgets('production is labelled as such and Sign out calls the shell', (tester) async {
      var signedOut = 0;
      useWindow(tester, const Size(1440, 900));
      await tester.pumpWidget(testApp(signedIn(const ProfilePage(environment: 'prod', apiHost: 'api.example.com'), onSignOut: () => signedOut++)));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Production'), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile-sign-out')));

      expect(signedOut, 1);
    });

    for (final entry in windowSizes.entries) {
      testWidgets('fits ${entry.key} with large text', (tester) async {
        useWindow(tester, entry.value, textScale: 1.5);
        await tester.pumpWidget(testApp(signedIn(const ProfilePage(environment: 'dev', apiHost: 'a-rather-long-host-name.example.com'))));
        await tester.pump(const Duration(milliseconds: 400));

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('ApiDocsPage', () {
    const docs = 'https://api.example.com/api/documentation';
    const spec = 'https://api.example.com/api/openapi.json';

    testWidgets('shows both links, opens them in a new tab when the platform can, and copies them', (tester) async {
      final opened = <String>[];
      final clipboard = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') clipboard.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      useWindow(tester, const Size(1440, 900));
      await tester.pumpWidget(testApp(signedIn(ApiDocsPage(documentationUrl: docs, specificationUrl: spec, canOpen: true, openInNewTab: (url) {
        opened.add(url);
        return true;
      }))));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byKey(const Key('swagger-url')), findsOneWidget);
      expect(find.text(docs), findsOneWidget);
      expect(find.text(spec), findsOneWidget);

      await tester.tap(find.byKey(const Key('swagger-open')));
      await tester.tap(find.byKey(const Key('openapi-open')));
      expect(opened, [docs, spec]);

      await tester.tap(find.byKey(const Key('swagger-copy')));
      await tester.pump();
      expect(clipboard, [docs]);
      expect(find.text('Link copied.'), findsOneWidget);
    });

    testWidgets('where a new tab is not possible only "Copy link" is offered', (tester) async {
      useWindow(tester, const Size(390, 844));
      await tester.pumpWidget(testApp(signedIn(const ApiDocsPage(documentationUrl: docs, specificationUrl: spec, canOpen: false))));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byKey(const Key('swagger-open')), findsNothing);
      expect(find.byKey(const Key('swagger-copy')), findsOneWidget);
    });

    for (final entry in windowSizes.entries) {
      testWidgets('fits ${entry.key} with large text', (tester) async {
        useWindow(tester, entry.value, textScale: 1.5);
        await tester.pumpWidget(testApp(signedIn(const ApiDocsPage(documentationUrl: docs, specificationUrl: spec, canOpen: true))));
        await tester.pump(const Duration(milliseconds: 400));

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('navigation chrome', () {
    Future<GoRouter> pumpApp(WidgetTester tester, Size size, {String start = '/dashboard'}) async {
      useWindow(tester, size);
      Widget page(ShellSection section, String text) => signedIn(ResponsiveScaffold(title: text, section: section, body: Center(child: Text('PAGE $text'))));
      final router = GoRouter(initialLocation: start, routes: [
        GoRoute(path: '/dashboard', builder: (_, _) => page(ShellSection.dashboard, 'Dashboard')),
        GoRoute(path: '/employees', builder: (_, _) => page(ShellSection.employees, 'Employees')),
        GoRoute(path: '/departments', builder: (_, _) => page(ShellSection.departments, 'Departments')),
        GoRoute(path: '/profile', builder: (_, _) => page(ShellSection.profile, 'Profile')),
        GoRoute(path: '/api-docs', builder: (_, _) => page(ShellSection.apiDocs, 'API documentation')),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      ));
      await tester.pumpAndSettle();
      return router;
    }

    testWidgets('desktop sidebar lists every area and highlights the current one', (tester) async {
      await pumpApp(tester, const Size(1440, 900), start: '/departments');

      for (final label in ['Dashboard', 'Employees', 'Departments', 'API documentation', 'Profile']) {
        expect(find.bySemanticsLabel(label), findsWidgets, reason: label);
      }
      expect(find.byType(NavigationBar), findsNothing);
      final selected = tester.getSemantics(find.bySemanticsLabel('Departments').first);
      expect(selected.flagsCollection.isSelected, ui.Tristate.isTrue, reason: 'the current area is announced as selected');
    });

    testWidgets('clicking a sidebar entry navigates there', (tester) async {
      await pumpApp(tester, const Size(1440, 900));

      await tester.tap(find.bySemanticsLabel('Departments').first);
      await tester.pumpAndSettle();
      expect(find.text('PAGE Departments'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('API documentation').first);
      await tester.pumpAndSettle();
      expect(find.text('PAGE API documentation'), findsOneWidget);
    });

    testWidgets('tablet shows a rail with every area', (tester) async {
      await pumpApp(tester, const Size(800, 1024));

      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('API docs'), findsOneWidget, reason: 'the short label fits the 88 dp rail');
      expect(find.text('Departments'), findsOneWidget);
    });

    testWidgets('phone: a bottom bar with the four daily areas that navigates', (tester) async {
      await pumpApp(tester, const Size(390, 844));

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.descendant(of: find.byType(NavigationBar), matching: find.text('API documentation')), findsNothing);
      expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);

      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Departments')));
      await tester.pumpAndSettle();

      expect(find.text('PAGE Departments'), findsOneWidget);
      expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 2);
    });

    testWidgets('phone: the account menu reaches Profile and API documentation', (tester) async {
      await pumpApp(tester, const Size(390, 844));

      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('API documentation'));
      await tester.pumpAndSettle();

      expect(find.text('PAGE API documentation'), findsOneWidget);
    });
  });
}
