import 'package:equatable/equatable.dart';

class Department extends Equatable {
  const Department({required this.id, required this.name});

  final int id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}
