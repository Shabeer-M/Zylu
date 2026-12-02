import '../../domain/entities/department_detail.dart';

/// API_SPECIFICATION §6.1. Unknown fields are ignored.
class DepartmentDetailModel {
  const DepartmentDetailModel(this.json);

  final Map<String, dynamic> json;

  DepartmentDetail toEntity() => DepartmentDetail(
        id: json['id'] as int,
        name: json['name'] as String,
        description: json['description'] as String?,
        employeesCount: json['employees_count'] as int,
      );
}

/// The write body: `description` is sent as null when blank so the server clears it.
Map<String, dynamic> departmentDraftToJson(DepartmentDraft draft) {
  final description = draft.description?.trim();
  return {'name': draft.name.trim(), 'description': (description == null || description.isEmpty) ? null : description};
}
