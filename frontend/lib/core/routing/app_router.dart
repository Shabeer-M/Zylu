import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/bloc/auth/auth_bloc.dart';
import '../../features/auth/presentation/bloc/login/login_bloc.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../di/injection_container.dart';
import 'go_router_refresh_stream.dart';
import 'routes.dart';

/// Central auth redirect (ADR-005 §7). While the session is being restored nothing redirects, so
/// a deep link such as /employees/5 survives a browser refresh (FF-15).
GoRouter createRouter(AuthBloc authBloc, {required List<RouteBase> appRoutes}) => GoRouter(
      initialLocation: Routes.employees,
      refreshListenable: GoRouterRefreshStream(authBloc.stream),
      redirect: (context, state) {
        final auth = authBloc.state;
        final atLogin = state.matchedLocation == Routes.login;
        if (auth is AuthUnknown) return null;
        if (auth is Unauthenticated) {
          if (atLogin) return null;
          return Uri(path: Routes.login, queryParameters: {'from': state.uri.toString()}).toString();
        }
        if (atLogin) {
          final from = state.uri.queryParameters['from'];
          return (from != null && from.startsWith('/') && !from.startsWith(Routes.login)) ? from : Routes.employees;
        }
        return null;
      },
      routes: [
        GoRoute(
          path: Routes.login,
          builder: (context, state) => BlocProvider(create: (_) => sl<LoginBloc>(), child: const LoginPage()),
        ),
        ...appRoutes,
      ],
      errorBuilder: (context, state) => Scaffold(
        appBar: AppBar(title: const Text('Not found')),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('This page does not exist.'),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => context.go(Routes.employees), child: const Text('Go to employees')),
          ]),
        ),
      ),
    );
