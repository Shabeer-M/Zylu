import 'package:dio/browser.dart';
import 'package:dio/dio.dart';
import 'package:web/web.dart' as web;

/// Web: the browser adapter with credentials, so the HttpOnly session cookie and the XSRF cookie
/// are sent cross-origin (localhost:8080 → localhost:8000).
void configureHttpAdapter(Dio dio) {
  dio.httpClientAdapter = BrowserHttpClientAdapter(withCredentials: true);
}

/// The JS-readable `XSRF-TOKEN` cookie (it holds no credential; the session cookie is HttpOnly).
String? readXsrfCookie() {
  for (final part in web.document.cookie.split(';')) {
    final cookie = part.trim();
    if (cookie.startsWith('XSRF-TOKEN=')) {
      return cookie.substring('XSRF-TOKEN='.length);
    }
  }
  return null;
}
