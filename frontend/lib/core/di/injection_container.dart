import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';

import '../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../features/auth/data/datasources/session_store.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/login.dart';
import '../../features/auth/domain/usecases/logout.dart';
import '../../features/auth/domain/usecases/restore_session.dart';
import '../../features/auth/presentation/bloc/auth/auth_bloc.dart';
import '../../features/auth/presentation/bloc/login/login_bloc.dart';
import '../../features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import '../../features/dashboard/data/repositories/dashboard_repository_impl.dart';
import '../../features/dashboard/domain/repositories/dashboard_repository.dart';
import '../../features/dashboard/domain/usecases/get_dashboard_summary.dart';
import '../../features/dashboard/presentation/bloc/dashboard_bloc.dart';
import '../../features/departments/data/datasources/department_remote_data_source.dart';
import '../../features/departments/data/repositories/department_repository_impl.dart';
import '../../features/departments/domain/repositories/department_repository.dart';
import '../../features/departments/domain/usecases/create_department.dart';
import '../../features/departments/domain/usecases/delete_department.dart';
import '../../features/departments/domain/usecases/get_all_departments.dart';
import '../../features/departments/domain/usecases/list_departments.dart';
import '../../features/departments/domain/usecases/update_department.dart';
import '../../features/departments/presentation/bloc/department_form/department_form_cubit.dart';
import '../../features/departments/presentation/bloc/department_list/department_list_bloc.dart';
import '../../features/departments/presentation/bloc/department_options/department_options_bloc.dart';
import '../../features/employees/data/datasources/employee_remote_data_source.dart';
import '../../features/employees/data/repositories/employee_repository_impl.dart';
import '../../features/employees/domain/repositories/employee_repository.dart';
import '../../features/employees/domain/usecases/create_employee.dart';
import '../../features/employees/domain/usecases/delete_employee.dart';
import '../../features/employees/domain/usecases/get_employee.dart';
import '../../features/employees/domain/usecases/get_employee_summary.dart';
import '../../features/employees/domain/usecases/get_employees.dart';
import '../../features/employees/domain/usecases/update_employee.dart';
import '../../features/employees/presentation/bloc/employee_detail/employee_detail_bloc.dart';
import '../../features/employees/presentation/bloc/employee_form/employee_form_bloc.dart';
import '../../features/employees/presentation/bloc/employee_list/employee_list_bloc.dart';
import '../../features/employees/presentation/bloc/employee_summary/employee_summary_bloc.dart';
import '../config/app_config.dart';
import '../network/api_error_mapper.dart';
import '../network/dio_factory.dart';
import '../session/session_expiry_notifier.dart';

final GetIt sl = GetIt.instance;

/// The single composition root (ARCHITECTURE §4.6). The web/mobile choice is made here only.
Future<void> configureDependencies(AppConfig config, {bool isWeb = kIsWeb}) async {
  await sl.reset();

  // core
  sl.registerSingleton<AppConfig>(config);
  sl.registerLazySingleton<SessionExpiryNotifier>(SessionExpiryNotifier.new);
  sl.registerLazySingleton<ApiErrorMapper>(() => const ApiErrorMapper());

  // session storage: web keeps nothing (HttpOnly cookie); mobile uses the Keychain/Keystore
  if (isWeb) {
    sl.registerLazySingleton<SessionStore>(() => const BrowserSessionStore());
  } else {
    sl.registerLazySingleton<SecureSessionStore>(
      () => SecureSessionStore(const FlutterSecureStorage(), platformName: defaultTargetPlatform.name),
    );
    sl.registerLazySingleton<SessionStore>(() => sl<SecureSessionStore>());
  }

  sl.registerLazySingleton<Dio>(() => createDio(
        config: sl(),
        sessionExpiryNotifier: sl(),
        isWeb: isWeb,
        readToken: () => sl<SessionStore>().readToken(),
      ));

  // auth
  sl.registerLazySingleton<AuthRemoteDataSource>(() => AuthRemoteDataSource(sl(), sl(), apiBaseUrl: config.apiBaseUrl));
  sl.registerLazySingleton<AuthRepository>(
    () => isWeb ? WebAuthRepository(sl()) : MobileAuthRepository(sl(), sl<SecureSessionStore>()),
  );
  sl.registerLazySingleton(() => Login(sl()));
  sl.registerLazySingleton(() => Logout(sl()));
  sl.registerLazySingleton(() => RestoreSession(sl()));
  sl.registerFactory(() => AuthBloc(sl(), sl(), sl(), sl()));
  sl.registerFactory(() => LoginBloc(sl()));

  // departments (dropdown options + management)
  sl.registerLazySingleton(() => DepartmentRemoteDataSource(sl(), sl()));
  sl.registerLazySingleton<DepartmentRepository>(() => DepartmentRepositoryImpl(sl()));
  sl.registerLazySingleton(() => GetAllDepartments(sl()));
  sl.registerLazySingleton(() => ListDepartments(sl()));
  sl.registerLazySingleton(() => CreateDepartment(sl()));
  sl.registerLazySingleton(() => UpdateDepartment(sl()));
  sl.registerLazySingleton(() => DeleteDepartment(sl()));
  sl.registerFactory(() => DepartmentOptionsBloc(sl()));
  sl.registerFactory(() => DepartmentListBloc(sl(), sl()));
  sl.registerFactoryParam<DepartmentFormCubit, int?, void>((id, _) => DepartmentFormCubit(sl(), sl(), editingId: id));

  // dashboard
  sl.registerLazySingleton(() => DashboardRemoteDataSource(sl(), sl()));
  sl.registerLazySingleton<DashboardRepository>(() => DashboardRepositoryImpl(sl()));
  sl.registerLazySingleton(() => GetDashboardSummary(sl()));
  sl.registerFactory(() => DashboardBloc(sl()));

  // employees
  sl.registerLazySingleton(() => EmployeeRemoteDataSource(sl(), sl()));
  sl.registerLazySingleton<EmployeeRepository>(() => EmployeeRepositoryImpl(sl()));
  sl.registerLazySingleton(() => GetEmployees(sl()));
  sl.registerLazySingleton(() => GetEmployee(sl()));
  sl.registerLazySingleton(() => CreateEmployee(sl()));
  sl.registerLazySingleton(() => UpdateEmployee(sl()));
  sl.registerLazySingleton(() => DeleteEmployee(sl()));
  sl.registerLazySingleton(() => GetEmployeeSummary(sl()));
  sl.registerFactory(() => EmployeeListBloc(sl()));
  sl.registerFactory(() => EmployeeSummaryBloc(sl()));
  sl.registerFactoryParam<EmployeeDetailBloc, int, void>((id, _) => EmployeeDetailBloc(sl(), sl(), employeeId: id));
  sl.registerFactoryParam<EmployeeFormBloc, int?, void>((id, _) => EmployeeFormBloc(sl(), sl(), sl(), employeeId: id));
}
