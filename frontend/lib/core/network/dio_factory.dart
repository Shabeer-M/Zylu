import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../session/session_expiry_notifier.dart';
import 'interceptors/auth_interceptor.dart';
import 'interceptors/logging_interceptor.dart';
import 'interceptors/unauthorized_interceptor.dart';
import 'interceptors/xsrf_interceptor.dart';
import 'platform/platform_http.dart';

/// Builds the single Dio instance. Web gets cookies + XSRF; mobile gets bearer tokens.
Dio createDio({
  required AppConfig config,
  required SessionExpiryNotifier sessionExpiryNotifier,
  required bool isWeb,
  required Future<String?> Function() readToken,
}) {
  final dio = Dio(BaseOptions(
    baseUrl: config.apiBaseUrl.toString(),
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 20),
    headers: {'Accept': 'application/json'},
  ));

  configureHttpAdapter(dio);

  if (isWeb) {
    dio.interceptors.add(XsrfInterceptor(readXsrfCookie));
  } else {
    dio.interceptors.add(AuthInterceptor(readToken));
  }
  dio.interceptors.add(UnauthorizedInterceptor(sessionExpiryNotifier));
  if (kDebugMode) {
    dio.interceptors.add(LoggingInterceptor());
  }

  return dio;
}
