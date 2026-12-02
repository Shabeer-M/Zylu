import 'package:flutter/widgets.dart';

/// Who is signed in and how to sign out, provided once at the top of the app and read by the
/// navigation chrome. Keeps `core` independent of any feature.
class AppShellScope extends InheritedWidget {
  const AppShellScope({super.key, required super.child, this.userName, this.userEmail, this.onSignOut});

  final String? userName;
  final String? userEmail;
  final VoidCallback? onSignOut;

  static AppShellScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppShellScope>();

  @override
  bool updateShouldNotify(AppShellScope oldWidget) => userName != oldWidget.userName || userEmail != oldWidget.userEmail || onSignOut != oldWidget.onSignOut;
}
