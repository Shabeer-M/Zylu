import 'package:flutter/material.dart';

import '../../../../core/widgets/app_avatar.dart';
import '../../domain/entities/employee.dart';

/// An employee's initials avatar. It is a [Hero], so the avatar glides from a list item into the
/// details page.
class EmployeeAvatar extends StatelessWidget {
  const EmployeeAvatar({super.key, required this.employee, this.size = 44, this.hero = true});

  final Employee employee;
  final double size;
  final bool hero;

  static Object heroTag(Employee employee) => 'employee-avatar-${employee.id}';

  @override
  Widget build(BuildContext context) {
    final avatar = AppAvatar(name: employee.fullName, seed: employee.id, size: size);
    return hero ? Hero(tag: heroTag(employee), child: avatar) : avatar;
  }
}
