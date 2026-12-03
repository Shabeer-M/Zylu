import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../../../employees/data/models/employee_model.dart';
import '../../domain/entities/dashboard_summary.dart';

class DashboardRemoteDataSource {
  DashboardRemoteDataSource(this._dio, this._mapper);

  final Dio _dio;
  final ApiErrorMapper _mapper;

  /// GET /dashboard/summary (API_SPECIFICATION §10). One request, one business date.
  Future<DashboardSummary> fetch() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('dashboard/summary');
      final body = response.data!;
      final data = body['data'] as Map<String, dynamic>;
      final employees = data['employees'] as Map<String, dynamic>;
      return DashboardSummary(
        totalEmployees: employees['total'] as int,
        activeEmployees: employees['active'] as int,
        inactiveEmployees: employees['inactive'] as int,
        longServiceEmployees: employees['long_service'] as int,
        totalDepartments: (data['departments'] as Map<String, dynamic>)['total'] as int,
        recentEmployees: [for (final item in data['recent_employees'] as List<dynamic>) EmployeeModel(item as Map<String, dynamic>).toEntity()],
        asOf: (body['meta'] as Map<String, dynamic>)['as_of'] as String,
      );
    } on AppException {
      rethrow;
    } on TypeError {
      throw const ServerException(message: 'Unexpected response from the server.');
    } catch (error) {
      throw _mapper.map(error);
    }
  }
}
