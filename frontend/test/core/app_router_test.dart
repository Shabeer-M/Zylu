import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/di/injection_container.dart';
import 'package:zylu_ems/core/routing/app_router.dart';
import 'package:zylu_ems/features/auth/domain/entities/auth_user.dart';
import 'package:zylu_ems/features/auth/presentation/bloc/auth/auth_bloc.dart';
import 'package:zylu_ems/features/auth/presentation/bloc/login/login_bloc.dart';

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class _LoginBloc extends MockBloc<LoginSubmitted, LoginState> implements LoginBloc {}

/// Deep links, auth redirects and URL reflection (FF-15), without any network.
void main() {
  late _AuthBloc auth;
  late StreamController<AuthState> states;
  late GoRouter router;

  setUp(() {
    final login = _LoginBloc();
    when(() => login.state).thenReturn(const LoginState());
    if (sl.isRegistered<LoginBloc>()) sl.unregister<LoginBloc>();
    sl.registerFactory<LoginBloc>(() => login);
    auth = _AuthBloc();
    states = StreamController<AuthState>.broadcast();
    when(() => auth.stream).thenAnswer((_) => states.stream);
  });

  tearDown(() async {
    router.dispose();
    await states.close();
    await sl.reset();
  });

  Future<void> start(WidgetTester tester, AuthState state, String initial) async {
    when(() => auth.state).thenReturn(state);
    router = createRouter(auth, appRoutes: [
      for (final path in ['/dashboard', '/departments', '/api-docs', '/profile', '/employees/new']) GoRoute(path: path, builder: (_, _) => Text('PAGE $path')),
      GoRoute(path: '/employees', builder: (_, _) => const Text('LIST'), routes: [
        GoRoute(path: ':id', builder: (_, s) => Text('DETAIL ${s.pathParameters['id']}'), routes: [GoRoute(path: 'edit', builder: (_, s) => Text('EDIT ${s.pathParameters['id']}'))]),
      ]),
    ]);
    router.go(initial);
    await tester.pumpWidget(BlocProvider<AuthBloc>.value(value: auth, child: MaterialApp.router(routerConfig: router)));
    await tester.pump();
  }

  String location() => router.routeInformationProvider.value.uri.toString();
  const user = AuthUser(id: 1, name: 'HR Admin', email: 'admin@example.com');

  testWidgets('while the session is restored a deep link is kept (no redirect)', (tester) async {
    await start(tester, const AuthUnknown(), '/employees/5');
    expect(find.text('DETAIL 5'), findsOneWidget);
    expect(location(), '/employees/5');
  });

  testWidgets('an unauthenticated deep link goes to login and remembers the target', (tester) async {
    await start(tester, const Unauthenticated(), '/employees/5/edit?x=1');
    expect(Uri.parse(location()).path, '/login');
    expect(Uri.parse(location()).queryParameters['from'], '/employees/5/edit?x=1');
  });

  testWidgets('signing in returns to the remembered route', (tester) async {
    await start(tester, const Unauthenticated(), '/employees/5');
    when(() => auth.state).thenReturn(const Authenticated(user));
    states.add(const Authenticated(user));
    await tester.pump();
    await tester.pump();
    expect(location(), '/employees/5');
    expect(find.text('DETAIL 5'), findsOneWidget);
  });

  testWidgets('an unsafe or login "from" falls back to the list', (tester) async {
    await start(tester, const Authenticated(user), '/login?from=https://evil.test');
    expect(location(), '/dashboard');
    router.go('/login?from=/login');
    await tester.pump();
    expect(location(), '/dashboard');
  });

  testWidgets('pushed pages are reflected in the address and back returns to the list', (tester) async {
    await start(tester, const Authenticated(user), '/employees');
    router.push('/employees/7');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(location(), '/employees/7');
    expect(find.text('DETAIL 7'), findsOneWidget);
    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(location(), '/employees');
  });

  testWidgets('every authenticated screen redirects a signed-out visitor to login and remembers it', (tester) async {
    for (final path in ['/dashboard', '/employees', '/employees/new', '/employees/3', '/employees/3/edit', '/departments', '/api-docs', '/profile']) {
      await start(tester, const Unauthenticated(), path);
      expect(Uri.parse(location()).path, '/login', reason: path);
      expect(Uri.parse(location()).queryParameters['from'], path, reason: path);
      if (path != '/profile') router.dispose();
    }
  });

  testWidgets('an unknown path shows the not-found page with a way back', (tester) async {
    await start(tester, const Authenticated(user), '/nope');
    expect(find.text('Page not found'), findsOneWidget);
    expect(find.text('Go to dashboard'), findsWidgets);
  });
}
