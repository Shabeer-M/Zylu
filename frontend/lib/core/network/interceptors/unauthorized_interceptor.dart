import 'package:dio/dio.dart';

import '../../session/session_expiry_notifier.dart';

/// A 401 on any protected call means the session or token is gone: notify AuthBloc.
/// `/auth/login` is ignored, because its 401 is "wrong credentials" (SECURITY_DESIGN §8).
class UnauthorizedInterceptor extends Interceptor {
  UnauthorizedInterceptor(this._notifier);

  final SessionExpiryNotifier _notifier;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == 401 && !err.requestOptions.path.contains('auth/login')) {
      _notifier.notifyExpired();
    }
    handler.next(err);
  }
}
