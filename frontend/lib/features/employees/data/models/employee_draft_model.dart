import '../../../../core/utils/date_format.dart';
import '../../domain/entities/employee_draft.dart';

/// API field names and YYYY-MM-DD (API_SPECIFICATION §5.4).
class EmployeeDraftModel {
  const EmployeeDraftModel(this.draft);

  final EmployeeDraft draft;

  Map<String, dynamic> toJson() => {
        'employee_code': draft.employeeCode,
        'first_name': draft.firstName,
        'last_name': draft.lastName,
        'email': draft.email,
        'phone': draft.phone,
        'designation': draft.designation,
        'department_id': draft.departmentId,
        'joining_date': DateDisplay.iso(draft.joiningDate),
        'status': draft.status.apiValue,
      };
}
