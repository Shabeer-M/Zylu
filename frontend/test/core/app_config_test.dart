import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/core/config/app_config.dart';

void main() {
  group('AppConfig.parse', () {
    test('accepts a dev http URL and normalises the trailing slash', () {
      final config = AppConfig.parse(environment: 'dev', apiBaseUrl: 'http://10.0.2.2:8000/api/v1', isRelease: false);

      expect(config.apiBaseUrl.toString(), 'http://10.0.2.2:8000/api/v1/');
      expect(config.isProduction, isFalse);
    });

    test('fails fast on a missing environment or URL', () {
      expect(() => AppConfig.parse(environment: '', apiBaseUrl: 'http://x/api/v1', isRelease: false), throwsA(isA<AppConfigError>()));
      expect(() => AppConfig.parse(environment: 'dev', apiBaseUrl: '', isRelease: false), throwsA(isA<AppConfigError>()));
      expect(() => AppConfig.parse(environment: 'dev', apiBaseUrl: 'localhost:8000', isRelease: false), throwsA(isA<AppConfigError>()));
    });

    test('release builds require https', () {
      expect(() => AppConfig.parse(environment: 'prod', apiBaseUrl: 'http://api.example.com/api/v1', isRelease: true), throwsA(isA<AppConfigError>()));
      expect(AppConfig.parse(environment: 'prod', apiBaseUrl: 'https://api.example.com/api/v1', isRelease: true).isProduction, isTrue);
    });
  });
}
