import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/departments/presentation/bloc/department_options/department_options_bloc.dart';
import '../../features/employees/presentation/bloc/employee_list/employee_list_bloc.dart';
import '../../features/employees/presentation/pages/employee_list_page.dart';
import '../di/injection_container.dart';
import 'routes.dart';

/// Authenticated routes. The ShellRoute scopes one DepartmentOptionsBloc (the complete department
/// list) to all employee screens (ARCHITECTURE §4.4).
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
          ),
        ],
      ),
    ];
