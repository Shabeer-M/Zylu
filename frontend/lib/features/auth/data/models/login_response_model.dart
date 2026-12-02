import 'auth_user_model.dart';

/// `{data: {user, token?}}` (API_SPECIFICATION §4.1). Session mode has no `token` key.
class LoginResponseModel {
  const LoginResponseModel({required this.user, this.accessToken});

  factory LoginResponseModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>;
    final token = data['token'];
    return LoginResponseModel(
      user: AuthUserModel.fromJson(data['user'] as Map<String, dynamic>),
      accessToken: token is Map<String, dynamic> ? token['access_token'] as String? : null,
    );
  }

  final AuthUserModel user;
  final String? accessToken;

  bool get containsToken => accessToken != null;
}
