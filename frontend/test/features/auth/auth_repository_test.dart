import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/exceptions.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/error/result.dart';
import 'package:zylu_ems/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:zylu_ems/features/auth/data/datasources/session_store.dart';
import 'package:zylu_ems/features/auth/data/models/auth_user_model.dart';
import 'package:zylu_ems/features/auth/data/models/login_response_model.dart';
import 'package:zylu_ems/features/auth/data/repositories/auth_repository_impl.dart';

class _Remote extends Mock implements AuthRemoteDataSource {}

class _Storage extends Mock implements FlutterSecureStorage {}

const _user = AuthUserModel(id: 1, name: 'HR Admin', email: 'admin@example.com');

void main() {
  late _Remote remote;

  setUp(() => remote = _Remote());

  group('WebAuthRepository (AC-16, AC-17)', () {
    test('fetches the CSRF cookie, then logs in without device_name', () async {
      when(() => remote.fetchCsrfCookie()).thenAnswer((_) async {});
      when(() => remote.login(email: any(named: 'email'), password: any(named: 'password'))).thenAnswer((_) async => const LoginResponseModel(user: _user));

      final result = await WebAuthRepository(remote).login(email: 'admin@example.com', password: 'pw');

      expect(result, isA<Success<dynamic>>());
      verifyInOrder([() => remote.fetchCsrfCookie(), () => remote.login(email: 'admin@example.com', password: 'pw')]);
      verifyNever(() => remote.login(email: any(named: 'email'), password: any(named: 'password'), deviceName: any(named: 'deviceName')));
    });

    test('a login response carrying a token is a ConfigurationFailure and is not used', () async {
      when(() => remote.fetchCsrfCookie()).thenAnswer((_) async {});
      when(() => remote.login(email: any(named: 'email'), password: any(named: 'password')))
          .thenAnswer((_) async => const LoginResponseModel(user: _user, accessToken: '1|leaked'));

      final result = await WebAuthRepository(remote).login(email: 'admin@example.com', password: 'pw');

      expect((result as FailureResult).failure, isA<ConfigurationFailure>());
      expect(await const BrowserSessionStore().readToken(), isNull, reason: 'The browser store can never hold a token.');
    });

    test('restore returns null on 401 and the user on success', () async {
      when(() => remote.me()).thenThrow(const UnauthorizedException(code: 'UNAUTHENTICATED'));
      expect((await WebAuthRepository(remote).restoreSession() as Success).value, isNull);

      when(() => remote.me()).thenAnswer((_) async => _user);
      expect((await WebAuthRepository(remote).restoreSession() as Success).value, _user.toEntity());
    });
  });

  group('MobileAuthRepository (AC-18)', () {
    late _Storage storage;
    late SecureSessionStore store;

    setUp(() {
      storage = _Storage();
      store = SecureSessionStore(storage, platformName: 'android');
      when(() => storage.read(key: 'device_name')).thenAnswer((_) async => 'zylu-android-abc12345');
      when(() => storage.write(key: any(named: 'key'), value: any(named: 'value'))).thenAnswer((_) async {});
      when(() => storage.delete(key: any(named: 'key'))).thenAnswer((_) async {});
    });

    test('always sends the per-install device name and stores the token only in secure storage', () async {
      when(() => remote.login(email: any(named: 'email'), password: any(named: 'password'), deviceName: any(named: 'deviceName')))
          .thenAnswer((_) async => const LoginResponseModel(user: _user, accessToken: '7|token'));

      final result = await MobileAuthRepository(remote, store).login(email: 'admin@example.com', password: 'pw');

      expect(result, isA<Success<dynamic>>());
      verify(() => remote.login(email: 'admin@example.com', password: 'pw', deviceName: 'zylu-android-abc12345')).called(1);
      verify(() => storage.write(key: 'auth_token', value: '7|token')).called(1);
    });

    test('a new install generates and keeps a device name', () async {
      when(() => storage.read(key: 'device_name')).thenAnswer((_) async => null);

      final name = await store.deviceName();

      expect(name, matches(RegExp(r'^zylu-android-[0-9a-z]{8}$')));
      verify(() => storage.write(key: 'device_name', value: name)).called(1);
    });

    test('restore without a stored token makes no request', () async {
      when(() => storage.read(key: 'auth_token')).thenAnswer((_) async => null);

      expect((await MobileAuthRepository(remote, store).restoreSession() as Success).value, isNull);
      verifyNever(() => remote.me());
    });

    test('restore with a rejected token clears it', () async {
      when(() => storage.read(key: 'auth_token')).thenAnswer((_) async => '7|old');
      when(() => remote.me()).thenThrow(const UnauthorizedException(code: 'UNAUTHENTICATED'));

      expect((await MobileAuthRepository(remote, store).restoreSession() as Success).value, isNull);
      verify(() => storage.delete(key: 'auth_token')).called(1);
    });

    test('logout revokes on the server and clears the token, even if it was already revoked', () async {
      when(() => remote.logout()).thenThrow(const UnauthorizedException());

      expect(await MobileAuthRepository(remote, store).logout(), isA<Success<void>>());
      verify(() => storage.delete(key: 'auth_token')).called(1);
    });

    test('invalid credentials surface as InvalidCredentialsFailure', () async {
      when(() => remote.login(email: any(named: 'email'), password: any(named: 'password'), deviceName: any(named: 'deviceName')))
          .thenThrow(const UnauthorizedException(code: 'INVALID_CREDENTIALS'));

      final result = await MobileAuthRepository(remote, store).login(email: 'admin@example.com', password: 'bad');

      expect((result as FailureResult).failure, isA<InvalidCredentialsFailure>());
      verifyNever(() => storage.write(key: 'auth_token', value: any(named: 'value')));
    });
  });
}
