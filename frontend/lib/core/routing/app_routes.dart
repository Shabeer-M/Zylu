import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/api_docs/presentation/pages/api_docs_page.dart';
import '../../features/auth/presentation/pages/profile_page.dart';
import '../../features/dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/departments/presentation/bloc/department_list/department_list_bloc.dart';
import '../../features/departments/presentation/bloc/department_options/department_options_bloc.dart';
import '../../features/departments/presentation/pages/departments_page.dart';
import '../../features/employees/presentation/bloc/employee_detail/employee_detail_bloc.dart';
import '../../features/employees/presentation/bloc/employee_form/employee_form_bloc.dart';
import '../../features/employees/presentation/bloc/employee_list/employee_list_bloc.dart';
import '../../features/employees/presentation/bloc/employee_summary/employee_summary_bloc.dart';
import '../../features/employees/presentation/pages/employee_detail_page.dart';
import '../../features/employees/presentation/pages/employee_form_page.dart';
import '../../features/employees/presentation/pages/employee_list_page.dart';
import '../config/app_config.dart';
import '../di/injection_container.dart';
import '../widgets/app_empty_state.dart';
import '../widgets/responsive_scaffold.dart';
import 'app_page_transition.dart';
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
            path: Routes.dashboard,
            pageBuilder: (context, state) => appPage(
              state: state,
              child: BlocProvider(create: (_) => sl<DashboardBloc>()..add(const DashboardRequested()), child: const DashboardPage()),
            ),
          ),
          GoRoute(
            path: Routes.departments,
            pageBuilder: (context, state) => appPage(
              state: state,
              child: BlocProvider(create: (_) => sl<DepartmentListBloc>()..add(const DepartmentListStarted()), child: const DepartmentsPage()),
            ),
          ),
          GoRoute(
            path: Routes.apiDocs,
            pageBuilder: (context, state) {
              // The documentation is served by the API, next to /api/v1 (same origin as the API).
              final origin = sl<AppConfig>().apiBaseUrl.origin;
              return appPage(state: state, child: ApiDocsPage(documentationUrl: '$origin/api/documentation', specificationUrl: '$origin/api/openapi.json'));
            },
          ),
          GoRoute(
            path: Routes.profile,
            pageBuilder: (context, state) {
              final config = sl<AppConfig>();
              return appPage(state: state, child: ProfilePage(environment: config.environment, apiHost: config.apiBaseUrl.host));
            },
          ),
          GoRoute(
            path: Routes.employees,
            pageBuilder: (context, state) => appPage(
              state: state,
              child: MultiBlocProvider(
                providers: [
                  BlocProvider(create: (_) => sl<EmployeeListBloc>()..add(const EmployeeListStarted())),
                  BlocProvider(create: (_) => sl<EmployeeSummaryBloc>()..add(const EmployeeSummaryRequested())),
                ],
                child: const EmployeeListPage(),
              ),
            ),
            routes: [
              GoRoute(
                path: 'new',
                pageBuilder: (context, state) => appPage(state: state, child: BlocProvider(create: (_) => sl<EmployeeFormBloc>(), child: const EmployeeFormPage())),
              ),
              GoRoute(
                path: ':id',
                pageBuilder: (context, state) => appPage(
                  state: state,
                  child: _withId(
                    state,
                    (id) => BlocProvider(
                      create: (_) => sl<EmployeeDetailBloc>(param1: id)..add(const EmployeeDetailRequested()),
                      child: const EmployeeDetailPage(),
                    ),
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    pageBuilder: (context, state) => appPage(
                      state: state,
                      child: _withId(
                        state,
                        (id) => BlocProvider(
                          create: (_) => sl<EmployeeFormBloc>(param1: id)..add(const EmployeeFormStarted()),
                          child: const EmployeeFormPage(),
                        ),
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
      ? ResponsiveScaffold(
          title: 'Not found',
          showBack: true,
          body: const AppEmptyState(kind: EmptyStateKind.noData, title: 'This employee does not exist', description: 'The link may be wrong, or the employee may have been deleted.'),
        )
      : build(id);
}
