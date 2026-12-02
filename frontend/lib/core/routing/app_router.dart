import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/bloc/auth/auth_bloc.dart';
import '../../features/auth/presentation/bloc/login/login_bloc.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../di/injection_container.dart';
import '../theme/app_colors.dart';
import '../widgets/app_button.dart';
import '../widgets/app_empty_state.dart';
import 'app_page_transition.dart';
import 'go_router_refresh_stream.dart';
import 'routes.dart';

/// Central auth redirect (ADR-005 §7). While the session is being restored nothing redirects, so
/// a deep link such as /employees/5 survives a browser refresh (FF-15).
GoRouter createRouter(AuthBloc authBloc, {required List<RouteBase> appRoutes}) {
  // Pushed pages (details, forms) update the browser address bar too, so refresh, bookmarks and
  // copied links land on the same screen.
  GoRouter.optionURLReflectsImperativeAPIs = true;

  return GoRouter(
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
        pageBuilder: (context, state) => appPage(state: state, child: BlocProvider(create: (_) => sl<LoginBloc>(), child: const LoginPage())),
      ),
      ...appRoutes,
    ],
    errorBuilder: (context, state) => Scaffold(
      backgroundColor: AppColors.backgroundSecondary,
      body: AppEmptyState(
        kind: EmptyStateKind.noData,
        title: 'Page not found',
        description: 'This page does not exist. It may have been moved or the link may be wrong.',
        action: AppButton(label: 'Go to employees', icon: Icons.groups_rounded, onPressed: () => context.go(Routes.employees)),
      ),
    ),
  );
}
