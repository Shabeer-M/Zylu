import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/di/injection_container.dart';
import 'core/routing/app_router.dart';
import 'core/routing/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_loading_state.dart';
import 'core/widgets/app_shell_scope.dart';
import 'features/auth/presentation/bloc/auth/auth_bloc.dart';

/// Hosts the app-scoped AuthBloc and the router (ARCHITECTURE §4.2).
class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final AuthBloc _authBloc = sl<AuthBloc>()..add(const AuthStarted());
  late final GoRouter _router = createRouter(_authBloc, appRoutes: appRoutes());

  @override
  void dispose() {
    _router.dispose();
    _authBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
        value: _authBloc,
        child: MaterialApp.router(
          title: 'Zylu Employees',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          themeMode: ThemeMode.light,
          routerConfig: _router,
          builder: (context, child) => BlocBuilder<AuthBloc, AuthState>(
            builder: (context, state) {
              final user = state is Authenticated ? state.user : null;
              return AppShellScope(
                userName: user?.name,
                userEmail: user?.email,
                onSignOut: user == null ? null : () => _authBloc.add(const AuthLogoutRequested()),
                child: state is AuthUnknown ? const Scaffold(body: AppLoadingState(message: 'Starting…')) : child!,
              );
            },
          ),
        ),
      );
}
