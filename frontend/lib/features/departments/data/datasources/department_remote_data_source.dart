import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/pagination/page.dart';
import '../../domain/entities/department_detail.dart';
import '../models/department_detail_model.dart';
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

  /// GET /departments for the management screen: one page with search and sort.
  Future<(List<DepartmentDetailModel>, PageMeta)> list(DepartmentQuery query, {required int page, required int perPage}) => _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>('departments', queryParameters: {
          'page': page,
          'per_page': perPage,
          'sort': query.sort.apiValue,
          if (query.search.trim().isNotEmpty) 'search': query.search.trim(),
        });
        final body = response.data!;
        return (
          [for (final item in body['data'] as List<dynamic>) DepartmentDetailModel(item as Map<String, dynamic>)],
          PageMeta.fromJson((body['meta'] as Map<String, dynamic>)['pagination'] as Map<String, dynamic>),
        );
      });

  Future<DepartmentDetailModel> create(DepartmentDraft draft) =>
      _guard(() async => _single(await _dio.post<Map<String, dynamic>>('departments', data: departmentDraftToJson(draft))));

  Future<DepartmentDetailModel> update(int id, DepartmentDraft draft) =>
      _guard(() async => _single(await _dio.put<Map<String, dynamic>>('departments/$id', data: departmentDraftToJson(draft))));

  Future<void> delete(int id) => _guard(() => _dio.delete<void>('departments/$id'));

  DepartmentDetailModel _single(Response<Map<String, dynamic>> response) => DepartmentDetailModel(response.data!['data'] as Map<String, dynamic>);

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
