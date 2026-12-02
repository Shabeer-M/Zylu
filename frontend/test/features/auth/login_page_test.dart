import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/features/auth/domain/entities/auth_user.dart';
import 'package:zylu_ems/features/auth/presentation/bloc/auth/auth_bloc.dart';
import 'package:zylu_ems/features/auth/presentation/bloc/login/login_bloc.dart';
import 'package:zylu_ems/features/auth/presentation/pages/login_page.dart';

import '../../helpers/test_app.dart';

class _LoginBloc extends MockBloc<LoginSubmitted, LoginState> implements LoginBloc {}

class _AuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

void main() {
  setUpAll(() => registerFallbackValue(const LoginSubmitted(email: '', password: '')));

  late _LoginBloc loginBloc;
  late _AuthBloc authBloc;

  setUp(() {
    loginBloc = _LoginBloc();
    authBloc = _AuthBloc();
    when(() => authBloc.state).thenReturn(const Unauthenticated());
    when(() => loginBloc.state).thenReturn(const LoginState());
  });

  Future<void> pump(WidgetTester tester, {Size size = const Size(1440, 900)}) async {
    useWindow(tester, size);
    await tester.pumpWidget(testApp(MultiBlocProvider(
      providers: [BlocProvider<LoginBloc>.value(value: loginBloc), BlocProvider<AuthBloc>.value(value: authBloc)],
      child: const LoginPage(),
    )));
    await tester.pump();
  }

  bool submitEnabled(WidgetTester tester) => tester.widget<ButtonStyleButton>(find.descendant(of: find.byKey(const Key('login-submit')), matching: find.bySubtype<ButtonStyleButton>())).enabled;

  testWidgets('validates the fields before submitting', (tester) async {
    await pump(tester);

    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    verifyNever(() => loginBloc.add(any()));
  });

  testWidgets('rejects a malformed email', (tester) async {
    await pump(tester);

    await tester.enterText(find.byKey(const Key('login-email')), 'not-an-email');
    await tester.enterText(find.byKey(const Key('login-password')), 'secret');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    expect(find.text('Enter a valid email address'), findsOneWidget);
  });

  testWidgets('submits trimmed-form credentials to the BLoC', (tester) async {
    await pump(tester);

    await tester.enterText(find.byKey(const Key('login-email')), 'admin@example.com');
    await tester.enterText(find.byKey(const Key('login-password')), 'Correct-Horse-Battery-42');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    verify(() => loginBloc.add(const LoginSubmitted(email: 'admin@example.com', password: 'Correct-Horse-Battery-42'))).called(1);
  });

  testWidgets('the password can be revealed and hidden again', (tester) async {
    await pump(tester);
    TextField field() => tester.widget<TextField>(find.descendant(of: find.byKey(const Key('login-password')), matching: find.byType(TextField)));

    expect(field().obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(field().obscureText, isFalse);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(field().obscureText, isTrue);
  });

  testWidgets('disables submit and shows progress while signing in', (tester) async {
    when(() => loginBloc.state).thenReturn(const LoginState(status: LoginStatus.submitting));
    await pump(tester);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Signing in…'), findsOneWidget);
    await tester.tap(find.byKey(const Key('login-submit')));
    verifyNever(() => loginBloc.add(any()));
  });

  testWidgets('shows the generic invalid-credentials error', (tester) async {
    when(() => loginBloc.state).thenReturn(const LoginState(status: LoginStatus.failure, failure: InvalidCredentialsFailure()));
    await pump(tester);

    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(submitEnabled(tester), isTrue);
  });

  testWidgets('shows rate limiting clearly', (tester) async {
    when(() => loginBloc.state).thenReturn(LoginState(status: LoginStatus.failure, failure: RateLimitedFailure(retryAfter: const Duration(seconds: 30))));
    await pump(tester);

    expect(find.textContaining('Try again in 30 seconds'), findsOneWidget);
  });

  testWidgets('shows why the user was signed out (FF-14)', (tester) async {
    when(() => authBloc.state).thenReturn(const Unauthenticated(message: 'Your session has expired. Please sign in again.'));
    await pump(tester);

    expect(find.text('Your session has expired. Please sign in again.'), findsOneWidget);
  });

  testWidgets('hands a successful login to the AuthBloc', (tester) async {
    whenListen(loginBloc, Stream.value(LoginState(status: LoginStatus.success, user: _user)), initialState: const LoginState());
    await pump(tester);
    await tester.pump();

    verify(() => authBloc.add(AuthLoggedIn(_user))).called(1);
  });

  for (final entry in windowSizes.entries) {
    testWidgets('lays out without overflow at ${entry.key}', (tester) async {
      when(() => loginBloc.state).thenReturn(const LoginState(status: LoginStatus.failure, failure: InvalidCredentialsFailure()));
      await pump(tester, size: entry.value);

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('login-submit')), findsOneWidget);
    });
  }

  testWidgets('survives large text without overflow', (tester) async {
    useWindow(tester, const Size(320, 640), textScale: 1.6);
    await tester.pumpWidget(testApp(MultiBlocProvider(
      providers: [BlocProvider<LoginBloc>.value(value: loginBloc), BlocProvider<AuthBloc>.value(value: authBloc)],
      child: const LoginPage(),
    )));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}

const _user = AuthUser(id: 1, name: 'HR Admin', email: 'admin@example.com');
