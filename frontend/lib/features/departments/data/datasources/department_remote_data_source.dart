import 'package:dio/dio.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/pagination/page.dart';
import '../models/department_model.dart';

/// More departments than the safety cap: reported, never truncated (TR6).
class DepartmentListTooLargeException implements Exception {
  const DepartmentListTooLargeException();
}

class DepartmentRemoteDataSource {
  DepartmentRemoteDataSource(this._dio, this._mapper);

  static const perPage = 100;
  static const maxPages = 20;

  final Dio _dio;
  final ApiErrorMapper _mapper;

  /// GET /departments?per_page=100&sort=name&page=n for n = 1.. until the last page, merged and
  /// de-duplicated by id (API_SPECIFICATION §6.2). A failure on any page fails the whole call.
  Future<List<DepartmentModel>> fetchAll() async {
    final byId = <int, DepartmentModel>{};
    var page = 1;
    while (true) {
      if (page > maxPages) throw const DepartmentListTooLargeException();
      final Response<Map<String, dynamic>> response;
      try {
        response = await _dio.get<Map<String, dynamic>>('departments', queryParameters: {'per_page': perPage, 'sort': 'name', 'page': page});
      } catch (error) {
        throw _mapper.map(error);
      }
      final body = response.data!;
      for (final item in body['data'] as List<dynamic>) {
        final model = DepartmentModel.fromJson(item as Map<String, dynamic>);
        byId.putIfAbsent(model.id, () => model);
      }
      final meta = PageMeta.fromJson((body['meta'] as Map<String, dynamic>)['pagination'] as Map<String, dynamic>);
      if (meta.currentPage >= meta.lastPage) break;
      page++;
    }
    return byId.values.toList();
  }
}
