import 'package:dio/dio.dart';

/// Web only: copies the `XSRF-TOKEN` cookie into `X-XSRF-TOKEN` on state-changing requests
/// (Sanctum SPA CSRF protection, SECURITY_DESIGN §2.3).
class XsrfInterceptor extends Interceptor {
  XsrfInterceptor(this._readXsrfCookie);

  final String? Function() _readXsrfCookie;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.method.toUpperCase() != 'GET' && options.method.toUpperCase() != 'HEAD') {
      final token = _readXsrfCookie();
      if (token != null && token.isNotEmpty) {
        options.headers['X-XSRF-TOKEN'] = Uri.decodeComponent(token);
      }
    }
    handler.next(options);
  }
}
