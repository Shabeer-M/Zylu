import '../../../../core/error/result.dart';
import '../entities/auth_user.dart';

/// Web and mobile implement this differently (ADR-003); the domain and BLoCs never know which.
abstract interface class AuthRepository {
  Future<Result<AuthUser>> login({required String email, required String password});

  /// The signed-in user, or null when there is no valid session/token.
  Future<Result<AuthUser?>> restoreSession();

  Future<Result<void>> logout();

  /// Forgets local credentials after the server reported the session as expired (401).
  Future<void> clearLocalSession();
}
