import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';
import '../datasources/session_store.dart';

/// Android/iOS: token mode. Always sends device_name; the token goes only to secure storage.
class MobileAuthRepository implements AuthRepository {
  MobileAuthRepository(this._remote, this._store);

  final AuthRemoteDataSource _remote;
  final SecureSessionStore _store;

  @override
  Future<Result<AuthUser>> login({required String email, required String password}) async {
    try {
      final response = await _remote.login(email: email, password: password, deviceName: await _store.deviceName());
      final token = response.accessToken;
      if (token == null) return const FailureResult(ServerFailure('The server did not return a token.'));
      await _store.saveToken(token);
      return Success(response.user.toEntity());
    } on AppException catch (e) {
      return FailureResult(e.toFailure());
    }
  }

  @override
  Future<Result<AuthUser?>> restoreSession() async {
    if (await _store.readToken() == null) return const Success(null);
    try {
      return Success((await _remote.me()).toEntity());
    } on UnauthorizedException {
      await _store.clear();
      return const Success(null);
    } on AppException catch (e) {
      return FailureResult(e.toFailure());
    }
  }

  @override
  Future<Result<void>> logout() async {
    try {
      await _remote.logout();
    } on UnauthorizedException {
      // Already revoked or expired: signing out locally is all that is left to do.
    } on AppException catch (e) {
      await _store.clear();
      return FailureResult(e.toFailure());
    }
    await _store.clear();
    return const Success(null);
  }

  @override
  Future<void> clearLocalSession() => _store.clear();
}

/// Web: Sanctum cookie session only. Never sends device_name, never stores a token, and treats
/// a token in the login response as a misconfiguration (SECURITY_DESIGN §2.4, AC-17).
class WebAuthRepository implements AuthRepository {
  WebAuthRepository(this._remote);

  final AuthRemoteDataSource _remote;

  @override
  Future<Result<AuthUser>> login({required String email, required String password}) async {
    try {
      await _remote.fetchCsrfCookie();
      final response = await _remote.login(email: email, password: password);
      if (response.containsToken) {
        // Discarded: never stored, never used. Fail loudly instead of silently using tokens.
        return const FailureResult(ConfigurationFailure());
      }
      return Success(response.user.toEntity());
    } on AppException catch (e) {
      return FailureResult(e.toFailure());
    }
  }

  @override
  Future<Result<AuthUser?>> restoreSession() async {
    try {
      return Success((await _remote.me()).toEntity());
    } on UnauthorizedException {
      return const Success(null);
    } on AppException catch (e) {
      return FailureResult(e.toFailure());
    }
  }

  @override
  Future<Result<void>> logout() async {
    try {
      await _remote.logout();
      return const Success(null);
    } on UnauthorizedException {
      return const Success(null);
    } on AppException catch (e) {
      return FailureResult(e.toFailure());
    }
  }

  @override
  Future<void> clearLocalSession() async {}
}
