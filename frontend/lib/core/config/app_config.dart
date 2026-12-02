import 'package:flutter/foundation.dart';

/// Thrown at startup when the compile-time configuration is unusable (fail fast).
class AppConfigError implements Exception {
  const AppConfigError(this.message);

  final String message;

  @override
  String toString() => 'AppConfigError: $message';
}

/// Compile-time configuration from `--dart-define-from-file=config/<env>.json`
/// (PLATFORM_CONFIGURATION §3.1).
class AppConfig {
  const AppConfig._({required this.environment, required this.apiBaseUrl});

  final String environment;
  final Uri apiBaseUrl;

  bool get isProduction => environment == 'prod';

  static AppConfig fromEnvironment() => parse(
        environment: const String.fromEnvironment('APP_ENV'),
        apiBaseUrl: const String.fromEnvironment('API_BASE_URL'),
        isRelease: kReleaseMode,
      );

  /// Validates raw values: APP_ENV is `dev` or `prod`; API_BASE_URL is an absolute http(s) URL,
  /// and release builds require https.
  static AppConfig parse({required String environment, required String apiBaseUrl, required bool isRelease}) {
    if (environment != 'dev' && environment != 'prod') {
      throw AppConfigError('APP_ENV must be "dev" or "prod" (got "$environment"). Run with --dart-define-from-file=config/<file>.json.');
    }
    final uri = Uri.tryParse(apiBaseUrl.trim());
    if (apiBaseUrl.trim().isEmpty || uri == null || !uri.hasAuthority || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const AppConfigError('API_BASE_URL must be an absolute http(s) URL such as http://localhost:8000/api/v1.');
    }
    if (isRelease && uri.scheme != 'https') {
      throw const AppConfigError('Release builds require an https API_BASE_URL.');
    }
    final normalised = uri.path.endsWith('/') ? uri : uri.replace(path: '${uri.path}/');
    return AppConfig._(environment: environment, apiBaseUrl: normalised);
  }
}
