import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/app_empty_state.dart';
import 'app_config.dart';

/// Shown instead of the app when the compile-time configuration is unusable, so a bad build never
/// ends in a blank page. Compile-time values cannot change at runtime, so there is deliberately no
/// retry button: the build has to be redone with a valid config file. The message comes from
/// [AppConfigError] and only ever names the variable and the rule, never a secret.
class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key, required this.error});

  final AppConfigError error;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Zylu Employees',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        themeMode: ThemeMode.light,
        home: Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              child: AppEmptyState(
                key: const Key('config-error'),
                kind: EmptyStateKind.error,
                title: 'The app is not configured correctly',
                description: '${error.message}\n\nRebuild the app with a valid --dart-define-from-file=config/<env>.json (see the README, "Build and run").',
              ),
            ),
          ),
        ),
      );
}
