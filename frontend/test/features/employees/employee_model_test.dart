import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/features/employees/data/models/employee_model.dart';
import 'package:zylu_ems/features/employees/domain/entities/employment_status.dart';

import '../../helpers/fixtures.dart';

void main() {
  test('maps every field, copies the server-computed highlight and ignores unknown fields', () {
    final entity = EmployeeModel(employeeJson(42, phone: '+91 98450 12345')).toEntity();

    expect(entity.id, 42);
    expect(entity.fullName, 'Ananya Rao');
    expect(entity.department.name, 'Engineering');
    expect(entity.status, EmploymentStatus.active);
    expect(entity.isHighlighted, isTrue);
    expect(entity.yearsOfService, 5);
    expect(entity.phone, '+91 98450 12345');
  });

  test('joining_date is a date-only UTC value (no timezone off-by-one)', () {
    final date = EmployeeModel(employeeJson(1)).toEntity().joiningDate;

    expect(date, DateTime.utc(2021, 11, 30));
    expect(date.isUtc, isTrue);
  });

  test('a nullable phone stays null and status inactive is parsed', () {
    final entity = EmployeeModel(employeeJson(1, status: 'inactive', highlighted: false)).toEntity();

    expect(entity.phone, isNull);
    expect(entity.isActive, isFalse);
    expect(entity.isHighlighted, isFalse);
  });
}
