import '../../domain/entities/auth_user.dart';

class AuthUserModel {
  const AuthUserModel({required this.id, required this.name, required this.email});

  factory AuthUserModel.fromJson(Map<String, dynamic> json) =>
      AuthUserModel(id: json['id'] as int, name: json['name'] as String, email: json['email'] as String);

  final int id;
  final String name;
  final String email;

  AuthUser toEntity() => AuthUser(id: id, name: name, email: email);
}
