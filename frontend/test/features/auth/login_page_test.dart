import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/features/auth/presentation/bloc/auth/auth_bloc.dart';
import 'package:zylu_ems/features/auth/presentation/bloc/login/login_bloc.dart';
import 'package:zylu_ems/features/auth/presentation/pages/login_page.dart';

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
  });

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(MaterialApp(
        home: MultiBlocProvider(providers: [
          BlocProvider<LoginBloc>.value(value: loginBloc),
          BlocProvider<AuthBloc>.value(value: authBloc),
        ], child: const LoginPage()),
      ));

  testWidgets('validates the fields before submitting', (tester) async {
    when(() => loginBloc.state).thenReturn(const LoginState());
    await pump(tester);

    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    verifyNever(() => loginBloc.add(any()));
  });

  testWidgets('disables submit while signing in', (tester) async {
    when(() => loginBloc.state).thenReturn(const LoginState(status: LoginStatus.submitting));
    await pump(tester);

    expect(tester.widget<FilledButton>(find.byKey(const Key('login-submit'))).onPressed, isNull);
  });

  testWidgets('shows the generic invalid-credentials error', (tester) async {
    when(() => loginBloc.state).thenReturn(const LoginState(status: LoginStatus.failure, failure: InvalidCredentialsFailure()));
    await pump(tester);

    expect(find.text('Email or password is incorrect.'), findsOneWidget);
  });

  testWidgets('shows why the user was signed out (FF-14)', (tester) async {
    when(() => loginBloc.state).thenReturn(const LoginState());
    when(() => authBloc.state).thenReturn(const Unauthenticated(message: 'Your session has expired. Please sign in again.'));
    await pump(tester);

    expect(find.text('Your session has expired. Please sign in again.'), findsOneWidget);
  });
}
