import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/error/result.dart';
import 'package:zylu_ems/core/session/session_expiry_notifier.dart';
import 'package:zylu_ems/features/auth/domain/entities/auth_user.dart';
import 'package:zylu_ems/features/auth/domain/repositories/auth_repository.dart';
import 'package:zylu_ems/features/auth/domain/usecases/login.dart';
import 'package:zylu_ems/features/auth/domain/usecases/logout.dart';
import 'package:zylu_ems/features/auth/domain/usecases/restore_session.dart';
import 'package:zylu_ems/features/auth/presentation/bloc/auth/auth_bloc.dart';
import 'package:zylu_ems/features/auth/presentation/bloc/login/login_bloc.dart';

class _Repository extends Mock implements AuthRepository {}

const _admin = AuthUser(id: 1, name: 'HR Admin', email: 'admin@example.com');

void main() {
  late _Repository repository;
  late SessionExpiryNotifier notifier;

  setUp(() {
    repository = _Repository();
    notifier = SessionExpiryNotifier();
    when(() => repository.clearLocalSession()).thenAnswer((_) async {});
  });

  AuthBloc authBloc() => AuthBloc(RestoreSession(repository), Logout(repository), repository, notifier);

  blocTest<AuthBloc, AuthState>(
    'restores an existing session',
    setUp: () => when(() => repository.restoreSession()).thenAnswer((_) async => const Success(_admin)),
    build: authBloc,
    act: (bloc) => bloc.add(const AuthStarted()),
    expect: () => [const Authenticated(_admin)],
  );

  blocTest<AuthBloc, AuthState>(
    'no session → unauthenticated',
    setUp: () => when(() => repository.restoreSession()).thenAnswer((_) async => const Success(null)),
    build: authBloc,
    act: (bloc) => bloc.add(const AuthStarted()),
    expect: () => [const Unauthenticated()],
  );

  blocTest<AuthBloc, AuthState>(
    'a 401 anywhere signs the user out with a message (FF-14)',
    build: authBloc,
    seed: () => const Authenticated(_admin),
    act: (_) => notifier.notifyExpired(),
    expect: () => [const Unauthenticated(message: 'Your session has expired. Please sign in again.')],
    verify: (_) => verify(() => repository.clearLocalSession()).called(1),
  );

  blocTest<AuthBloc, AuthState>(
    'logout signs out',
    setUp: () => when(() => repository.logout()).thenAnswer((_) async => const Success(null)),
    build: authBloc,
    seed: () => const Authenticated(_admin),
    act: (bloc) => bloc.add(const AuthLogoutRequested()),
    expect: () => [const Unauthenticated()],
  );

  blocTest<LoginBloc, LoginState>(
    'submitting → success',
    setUp: () => when(() => repository.login(email: 'admin@example.com', password: 'pw')).thenAnswer((_) async => const Success(_admin)),
    build: () => LoginBloc(Login(repository)),
    act: (bloc) => bloc.add(const LoginSubmitted(email: ' admin@example.com ', password: 'pw')),
    expect: () => [const LoginState(status: LoginStatus.submitting), const LoginState(status: LoginStatus.success, user: _admin)],
  );

  blocTest<LoginBloc, LoginState>(
    'invalid credentials and rate limiting surface as failures',
    setUp: () => when(() => repository.login(email: any(named: 'email'), password: any(named: 'password')))
        .thenAnswer((_) async => FailureResult(RateLimitedFailure(retryAfter: const Duration(seconds: 30)))),
    build: () => LoginBloc(Login(repository)),
    act: (bloc) => bloc.add(const LoginSubmitted(email: 'a@b.co', password: 'x')),
    expect: () => [
      const LoginState(status: LoginStatus.submitting),
      LoginState(status: LoginStatus.failure, failure: RateLimitedFailure(retryAfter: const Duration(seconds: 30))),
    ],
  );
}
