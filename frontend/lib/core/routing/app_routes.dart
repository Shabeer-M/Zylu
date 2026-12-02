import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/bloc/auth/auth_bloc.dart';
import 'routes.dart';

/// Authenticated routes. (M8: placeholder until the employee screens land in M9/M10.)
List<RouteBase> appRoutes() => [
      GoRoute(
        path: Routes.employees,
        builder: (context, state) => Scaffold(
          appBar: AppBar(title: const Text('Employees'), actions: [
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
              onPressed: () => context.read<AuthBloc>().add(const AuthLogoutRequested()),
            ),
          ]),
          body: const Center(child: Text('Signed in')),
        ),
      ),
    ];
