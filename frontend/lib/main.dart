import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/config/config_error_app.dart';
import 'core/di/injection_container.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();

  final AppConfig config;
  try {
    config = AppConfig.fromEnvironment();
  } on AppConfigError catch (error) {
    // Never leave the user on a blank page (the release build rejects an http API URL by design).
    runApp(ConfigErrorApp(error: error));
    return;
  }
  await configureDependencies(config);

  runApp(const App());
}
