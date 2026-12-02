import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/core/config/app_config.dart';
import 'package:zylu_ems/core/config/config_error_app.dart';

void main() {
  testWidgets('an invalid configuration shows an explanatory screen, not a blank page', (tester) async {
    late AppConfigError error;
    try {
      AppConfig.parse(environment: 'dev', apiBaseUrl: 'http://localhost:8000/api/v1', isRelease: true);
    } on AppConfigError catch (e) {
      error = e;
    }
    await tester.pumpWidget(ConfigErrorApp(error: error));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('The app is not configured correctly'), findsOneWidget);
    expect(find.textContaining('Release builds require an https API_BASE_URL'), findsOneWidget);
    expect(find.textContaining('--dart-define-from-file'), findsOneWidget);
  });

  test('release still rejects http and accepts https (security requirement kept)', () {
    expect(() => AppConfig.parse(environment: 'prod', apiBaseUrl: 'http://x.test/api/v1', isRelease: true), throwsA(isA<AppConfigError>()));
    expect(AppConfig.parse(environment: 'prod', apiBaseUrl: 'https://x.test/api/v1', isRelease: true).apiBaseUrl.scheme, 'https');
  });
}
