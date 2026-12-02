import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/core/error/exceptions.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/network/api_error_mapper.dart';

DioException _response(int status, Map<String, dynamic> body, {Map<String, List<String>> headers = const {}}) {
  final options = RequestOptions(path: '/employees');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: options, statusCode: status, data: body, headers: Headers.fromMap(headers)),
  );
}

void main() {
  const mapper = ApiErrorMapper();

  test('network problems become NetworkFailure', () {
    final error = DioException(requestOptions: RequestOptions(), type: DioExceptionType.connectionError);
    expect(mapper.map(error).toFailure(), isA<NetworkFailure>());
  });

  test('401 INVALID_CREDENTIALS is distinct from an expired session', () {
    expect(mapper.map(_response(401, {'code': 'INVALID_CREDENTIALS', 'message': 'x'})).toFailure(), isA<InvalidCredentialsFailure>());
    expect(mapper.map(_response(401, {'code': 'UNAUTHENTICATED', 'message': 'x'})).toFailure(), isA<UnauthorizedFailure>());
  });

  test('422 keeps the field errors', () {
    final failure = mapper.map(_response(422, {
      'code': 'VALIDATION_FAILED',
      'message': 'The given data was invalid.',
      'errors': {'email': ['The email has already been taken.']},
    })).toFailure() as ValidationFailure;

    expect(failure.firstErrorFor('email'), 'The email has already been taken.');
  });

  test('404, 409, 429 with Retry-After and 500 map to their failures', () {
    expect(mapper.map(_response(404, {'code': 'EMPLOYEE_NOT_FOUND'})).toFailure(), isA<NotFoundFailure>());
    final conflict = mapper.map(_response(409, {'code': 'DEPARTMENT_HAS_EMPLOYEES', 'message': 'In use.'})).toFailure() as ConflictFailure;
    expect(conflict.code, 'DEPARTMENT_HAS_EMPLOYEES');
    final limited = mapper.map(_response(429, {'code': 'TOO_MANY_REQUESTS'}, headers: {'retry-after': ['42']})).toFailure() as RateLimitedFailure;
    expect(limited.retryAfter, const Duration(seconds: 42));
    expect(mapper.map(_response(500, {'code': 'SERVER_ERROR'})).toFailure(), isA<ServerFailure>());
  });

  test('non-Dio errors become ServerException', () {
    expect(mapper.map(StateError('boom')), isA<ServerException>());
  });
}
