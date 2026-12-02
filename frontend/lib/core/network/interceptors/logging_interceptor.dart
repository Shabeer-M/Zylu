import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Debug builds only: method, path and status. Authorization, cookies and bodies are never logged.
class LoggingInterceptor extends Interceptor {
  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    debugPrint('[api] ${response.requestOptions.method} ${response.requestOptions.path} → ${response.statusCode}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    debugPrint('[api] ${err.requestOptions.method} ${err.requestOptions.path} → ${err.response?.statusCode ?? err.type.name}');
    handler.next(err);
  }
}
