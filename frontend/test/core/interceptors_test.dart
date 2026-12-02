import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/core/network/interceptors/auth_interceptor.dart';
import 'package:zylu_ems/core/network/interceptors/unauthorized_interceptor.dart';
import 'package:zylu_ems/core/network/interceptors/xsrf_interceptor.dart';
import 'package:zylu_ems/core/session/session_expiry_notifier.dart';

class _Handler extends RequestInterceptorHandler {
  RequestOptions? passed;

  @override
  void next(RequestOptions requestOptions) => passed = requestOptions;
}

class _ErrorHandler extends ErrorInterceptorHandler {
  @override
  void next(DioException error) {}
}

DioException _error(String path, int status) {
  final options = RequestOptions(path: path);
  return DioException(requestOptions: options, response: Response(requestOptions: options, statusCode: status));
}

void main() {
  test('the XSRF interceptor copies the decoded cookie on state-changing requests only', () {
    final interceptor = XsrfInterceptor(() => 'abc%3D%3D');
    final post = _Handler();
    final get = _Handler();

    interceptor.onRequest(RequestOptions(path: '/x', method: 'POST'), post);
    interceptor.onRequest(RequestOptions(path: '/x', method: 'GET'), get);

    expect(post.passed!.headers['X-XSRF-TOKEN'], 'abc==');
    expect(get.passed!.headers.containsKey('X-XSRF-TOKEN'), isFalse);
  });

  test('the auth interceptor adds the bearer token when one is stored', () async {
    final handler = _Handler();
    await AuthInterceptor(() async => '7|secret').onRequest(RequestOptions(path: '/x'), handler);
    expect(handler.passed!.headers['Authorization'], 'Bearer 7|secret');

    final none = _Handler();
    await AuthInterceptor(() async => null).onRequest(RequestOptions(path: '/x'), none);
    expect(none.passed!.headers.containsKey('Authorization'), isFalse);
  });

  test('a 401 on a protected call notifies session expiry, but not on login', () async {
    final notifier = SessionExpiryNotifier();
    var expirations = 0;
    notifier.expirations.listen((_) => expirations++);
    final interceptor = UnauthorizedInterceptor(notifier);

    interceptor.onError(_error('auth/login', 401), _ErrorHandler());
    interceptor.onError(_error('employees', 404), _ErrorHandler());
    interceptor.onError(_error('employees', 401), _ErrorHandler());
    await Future<void>.delayed(Duration.zero);

    expect(expirations, 1);
  });
}
