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
}
