import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../models/auth_user_model.dart';
import '../models/login_response_model.dart';

/// HTTP calls for API_SPECIFICATION §4. Throws AppExceptions (via ApiErrorMapper).
class AuthRemoteDataSource {
  AuthRemoteDataSource(this._dio, this._mapper, {required Uri apiBaseUrl}) : _csrfCookieUrl = apiBaseUrl.resolve('/sanctum/csrf-cookie');

  final Dio _dio;
  final ApiErrorMapper _mapper;
  final Uri _csrfCookieUrl;

  /// Web only: GET /sanctum/csrf-cookie (unversioned, at the API origin) sets XSRF-TOKEN.
  Future<void> fetchCsrfCookie() => _guard(() => _dio.getUri<void>(_csrfCookieUrl));

  Future<LoginResponseModel> login({required String email, required String password, String? deviceName}) => _guard(() async {
        final response = await _dio.post<Map<String, dynamic>>('auth/login', data: {
          'email': email,
          'password': password,
          'device_name': ?deviceName,
        });
        return LoginResponseModel.fromJson(response.data!);
      });

  Future<AuthUserModel> me() => _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>('auth/me');
        return AuthUserModel.fromJson(response.data!['data'] as Map<String, dynamic>);
      });

  Future<void> logout() => _guard(() => _dio.post<void>('auth/logout'));

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } catch (error) {
      throw _mapper.map(error);
    }
  }
}
