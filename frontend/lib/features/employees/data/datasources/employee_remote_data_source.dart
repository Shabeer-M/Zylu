import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/pagination/page.dart';
import '../../domain/entities/employee_query.dart';
import '../models/employee_model.dart';

class EmployeeRemoteDataSource {
  EmployeeRemoteDataSource(this._dio, this._mapper);

  final Dio _dio;
  final ApiErrorMapper _mapper;

  Future<(List<EmployeeModel>, PageMeta)> list(EmployeeQuery query, {required int page, required int perPage}) => _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>('employees', queryParameters: {
          'page': page,
          'per_page': perPage,
          'sort': query.sort.apiValue,
          if (query.search.trim().isNotEmpty) 'search': query.search.trim(),
          if (query.status != null) 'status': query.status!.apiValue,
          if (query.departmentId != null) 'department_id': query.departmentId,
          if (query.highlightedOnly) 'highlighted': 'true',
        });
        final body = response.data!;
        return (
          [for (final item in body['data'] as List<dynamic>) EmployeeModel(item as Map<String, dynamic>)],
          PageMeta.fromJson((body['meta'] as Map<String, dynamic>)['pagination'] as Map<String, dynamic>),
        );
      });

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AppException {
      rethrow;
    } on TypeError {
      throw const ServerException(message: 'Unexpected response from the server.');
    } catch (error) {
      throw _mapper.map(error);
    }
  }
}
