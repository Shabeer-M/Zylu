import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/departments/presentation/bloc/department_options/department_options_bloc.dart';
import '../../features/employees/presentation/bloc/employee_detail/employee_detail_bloc.dart';
import '../../features/employees/presentation/bloc/employee_form/employee_form_bloc.dart';
import '../../features/employees/presentation/bloc/employee_list/employee_list_bloc.dart';
import '../../features/employees/presentation/pages/employee_detail_page.dart';
import '../../features/employees/presentation/pages/employee_form_page.dart';
import '../../features/employees/presentation/pages/employee_list_page.dart';
import '../di/injection_container.dart';
import 'routes.dart';

/// Authenticated routes. The ShellRoute scopes one DepartmentOptionsBloc (the complete department
/// list) to all employee screens (ARCHITECTURE §4.4). Every route is a real URL (FF-15).
List<RouteBase> appRoutes() => [
      ShellRoute(
        builder: (context, state, child) => BlocProvider(
          create: (_) => sl<DepartmentOptionsBloc>()..add(const DepartmentOptionsRequested()),
          child: child,
        ),
        routes: [
          GoRoute(
            path: Routes.employees,
            builder: (context, state) => BlocProvider(
              create: (_) => sl<EmployeeListBloc>()..add(const EmployeeListStarted()),
              child: const EmployeeListPage(),
            ),
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => BlocProvider(create: (_) => sl<EmployeeFormBloc>(), child: const EmployeeFormPage()),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => _withId(
                  state,
                  (id) => BlocProvider(
                    create: (_) => sl<EmployeeDetailBloc>(param1: id)..add(const EmployeeDetailRequested()),
                    child: const EmployeeDetailPage(),
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => _withId(
                      state,
                      (id) => BlocProvider(
                        create: (_) => sl<EmployeeFormBloc>(param1: id)..add(const EmployeeFormStarted()),
                        child: const EmployeeFormPage(),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ];

/// Non-numeric ids (e.g. /employees/abc) are "not found", like the API (API_SPECIFICATION §1).
Widget _withId(GoRouterState state, Widget Function(int id) build) {
  final id = int.tryParse(state.pathParameters['id'] ?? '');
  return id == null || id < 1
      ? Scaffold(appBar: AppBar(title: const Text('Not found')), body: const Center(child: Text('This employee does not exist.')))
      : build(id);
}
