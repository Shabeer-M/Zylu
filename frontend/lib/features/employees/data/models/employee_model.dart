import '../../../../core/utils/date_format.dart';
import '../../domain/entities/employee.dart';
import '../../domain/entities/employment_status.dart';

/// API_SPECIFICATION §5.1. Unknown fields are ignored; `is_highlighted` and `years_of_service`
/// are copied as served.
class EmployeeModel {
  const EmployeeModel(this.json);

  final Map<String, dynamic> json;

  Employee toEntity() {
    final department = json['department'] as Map<String, dynamic>;
    return Employee(
      id: json['id'] as int,
      employeeCode: json['employee_code'] as String,
      firstName: json['first_name'] as String,
      lastName: json['last_name'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String?,
      designation: json['designation'] as String,
      department: DepartmentRef(id: department['id'] as int, name: department['name'] as String),
      joiningDate: DateDisplay.parseIsoDate(json['joining_date'] as String),
      status: EmploymentStatus.fromApi(json['status'] as String),
      yearsOfService: json['years_of_service'] as int,
      isHighlighted: json['is_highlighted'] as bool,
    );
  }
}
