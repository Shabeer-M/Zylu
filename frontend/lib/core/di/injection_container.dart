import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

import '../config/app_config.dart';
import '../network/api_error_mapper.dart';
import '../network/dio_factory.dart';
import '../session/session_expiry_notifier.dart';

final GetIt sl = GetIt.instance;

/// The single composition root (ARCHITECTURE §4.6). Platform choices are made here only.
Future<void> configureDependencies(AppConfig config, {Future<String?> Function()? readToken}) async {
  await sl.reset();

  // core
  sl.registerSingleton<AppConfig>(config);
  sl.registerLazySingleton<SessionExpiryNotifier>(SessionExpiryNotifier.new);
  sl.registerLazySingleton<ApiErrorMapper>(() => const ApiErrorMapper());
  sl.registerLazySingleton<Dio>(() => createDio(
        config: sl(),
        sessionExpiryNotifier: sl(),
        isWeb: kIsWeb,
        readToken: readToken ?? () async => null,
      ));
}
