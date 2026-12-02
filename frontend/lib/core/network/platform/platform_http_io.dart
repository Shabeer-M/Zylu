import 'package:dio/dio.dart';

/// Android/iOS: Dio's default IO adapter; no cookies or XSRF (bearer tokens are used).
void configureHttpAdapter(Dio dio) {}

String? readXsrfCookie() => null;
