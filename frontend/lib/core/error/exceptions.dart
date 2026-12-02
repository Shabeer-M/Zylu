import 'failure.dart';

/// Data-layer exceptions produced by ApiErrorMapper; repositories turn them into Failures.
sealed class AppException implements Exception {
  const AppException({this.message});

  final String? message;

  Failure toFailure();
}

final class NetworkException extends AppException {
  const NetworkException();

  @override
  Failure toFailure() => const NetworkFailure();
}

final class UnauthorizedException extends AppException {
  const UnauthorizedException({this.code});

  final String? code;

  @override
  Failure toFailure() => code == 'INVALID_CREDENTIALS' ? const InvalidCredentialsFailure() : const UnauthorizedFailure();
}

final class ForbiddenException extends AppException {
  const ForbiddenException();

  @override
  Failure toFailure() => const ForbiddenFailure();
}

final class NotFoundException extends AppException {
  const NotFoundException();

  @override
  Failure toFailure() => const NotFoundFailure();
}

final class ConflictException extends AppException {
  const ConflictException({required this.code, super.message});

  final String code;

  @override
  Failure toFailure() => ConflictFailure(message ?? 'This conflicts with existing data.', code: code);
}

final class ValidationException extends AppException {
  const ValidationException({super.message, this.fieldErrors = const {}});

  final Map<String, List<String>> fieldErrors;

  @override
  Failure toFailure() => ValidationFailure(message ?? 'Please correct the highlighted fields.', fieldErrors: fieldErrors);
}

final class RateLimitedException extends AppException {
  const RateLimitedException({this.retryAfter});

  final Duration? retryAfter;

  @override
  Failure toFailure() => RateLimitedFailure(retryAfter: retryAfter);
}

final class ServerException extends AppException {
  const ServerException({super.message});

  @override
  Failure toFailure() => const ServerFailure();
}
