import '../../domain/entities/department.dart';

class DepartmentModel {
  const DepartmentModel({required this.id, required this.name});

  factory DepartmentModel.fromJson(Map<String, dynamic> json) => DepartmentModel(id: json['id'] as int, name: json['name'] as String);

  final int id;
  final String name;

  Department toEntity() => Department(id: id, name: name);
}
