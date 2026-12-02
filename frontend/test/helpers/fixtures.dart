import 'package:zylu_ems/core/pagination/page.dart';
import 'package:zylu_ems/features/employees/domain/entities/employee.dart';
import 'package:zylu_ems/features/employees/domain/entities/employment_status.dart';

Employee employee(int id, {bool highlighted = false, EmploymentStatus status = EmploymentStatus.active, String first = 'Ananya'}) => Employee(
      id: id,
      employeeCode: 'ZYL-${id.toString().padLeft(4, '0')}',
      firstName: first,
      lastName: 'Rao',
      email: 'ananya$id@example.com',
      phone: null,
      designation: 'Engineer',
      department: const DepartmentRef(id: 1, name: 'Engineering'),
      joiningDate: DateTime.utc(2020, 1, 1),
      status: status,
      yearsOfService: 6,
      isHighlighted: highlighted,
    );

Page<Employee> page(List<Employee> items, {int current = 1, int last = 1}) =>
    Page(items: items, meta: PageMeta(currentPage: current, lastPage: last, perPage: 20, total: last * 20));

Map<String, dynamic> employeeJson(int id, {bool highlighted = true, String status = 'active', String? phone}) => {
      'id': id,
      'employee_code': 'ZYL-$id',
      'first_name': 'Ananya',
      'last_name': 'Rao',
      'full_name': 'Ananya Rao',
      'email': 'ananya@example.com',
      'phone': phone,
      'designation': 'Senior Engineer',
      'department': {'id': 3, 'name': 'Engineering'},
      'joining_date': '2021-11-30',
      'status': status,
      'years_of_service': 5,
      'is_highlighted': highlighted,
      'created_at': '2026-11-02T10:15:00Z',
      'updated_at': '2026-11-20T08:01:44Z',
      'a_future_field': 'ignored',
    };
