import 'package:equatable/equatable.dart';

/// Every expected error, as a value (ADR-005 §3). Pure Dart.
sealed class Failure extends Equatable {
  const Failure(this.message);

  /// A short, user-facing explanation.
  final String message;

  @override
  List<Object?> get props => [message];
}

final class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'Cannot reach the server. Check your connection and try again.']);
}

/// 401 on a protected call: the session or token is missing, expired or revoked.
final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure([super.message = 'Your session has expired. Please sign in again.']);
}

/// 401 INVALID_CREDENTIALS on login.
final class InvalidCredentialsFailure extends Failure {
  const InvalidCredentialsFailure([super.message = 'Email or password is incorrect.']);
}

final class ForbiddenFailure extends Failure {
  const ForbiddenFailure([super.message = 'You are not allowed to do this.']);
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure([super.message = 'It no longer exists. It may have been deleted.']);
}

final class ConflictFailure extends Failure {
  const ConflictFailure(super.message, {required this.code});

  final String code;

  @override
  List<Object?> get props => [message, code];
}

/// 422 with field errors keyed by API field name (e.g. `email`).
final class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {this.fieldErrors = const {}});

  final Map<String, List<String>> fieldErrors;

  String? firstErrorFor(String field) => fieldErrors[field]?.firstOrNull;

  @override
  List<Object?> get props => [message, fieldErrors];
}

final class RateLimitedFailure extends Failure {
  RateLimitedFailure({this.retryAfter})
      : super(retryAfter == null
            ? 'Too many attempts. Please try again later.'
            : 'Too many attempts. Try again in ${retryAfter.inSeconds} seconds.');

  final Duration? retryAfter;

  @override
  List<Object?> get props => [message, retryAfter];
}

final class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Something went wrong on the server. Please try again.']);
}

/// The deployment is misconfigured (e.g. the web client received a bearer token).
final class ConfigurationFailure extends Failure {
  const ConfigurationFailure([super.message = 'Web authentication is misconfigured. Please contact the administrator.']);
}

/// More departments than the 20-page safety cap (TR6, AC-48): never a truncated list.
final class DepartmentListTooLargeFailure extends Failure {
  const DepartmentListTooLargeFailure([super.message = 'There are too many departments to load (more than 2,000).']);
}
