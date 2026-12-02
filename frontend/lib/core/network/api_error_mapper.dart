import 'package:dio/dio.dart';

import '../error/exceptions.dart';

/// Maps Dio errors and the API error envelope (API_SPECIFICATION §3) to AppExceptions.
/// Branches on HTTP status and `code`, never on `message` text.
class ApiErrorMapper {
  const ApiErrorMapper();

  AppException map(Object error) {
    if (error is AppException) return error;
    if (error is! DioException) return const ServerException();

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return const NetworkException();
      case DioExceptionType.badResponse:
        return _fromResponse(error.response);
      case DioExceptionType.unknown:
        return error.response == null ? const NetworkException() : _fromResponse(error.response);
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
        return const ServerException();
    }
  }

  AppException _fromResponse(Response<dynamic>? response) {
    final body = response?.data;
    final envelope = body is Map ? body : const {};
    final code = envelope['code'] is String ? envelope['code'] as String : null;
    final message = envelope['message'] is String ? envelope['message'] as String : null;

    return switch (response?.statusCode) {
      401 => UnauthorizedException(code: code),
      403 => const ForbiddenException(),
      404 => const NotFoundException(),
      409 => ConflictException(code: code ?? 'CONFLICT', message: message),
      422 => ValidationException(message: message, fieldErrors: _fieldErrors(envelope['errors'])),
      429 => RateLimitedException(retryAfter: _retryAfter(response)),
      _ => ServerException(message: message),
    };
  }

  Map<String, List<String>> _fieldErrors(Object? errors) {
    if (errors is! Map) return const {};
    return {
      for (final entry in errors.entries)
        if (entry.key is String && entry.value is List) entry.key as String: [for (final m in entry.value as List) '$m'],
    };
  }

  Duration? _retryAfter(Response<dynamic>? response) {
    final seconds = int.tryParse(response?.headers.value('retry-after') ?? '');
    return seconds == null ? null : Duration(seconds: seconds);
  }
}
