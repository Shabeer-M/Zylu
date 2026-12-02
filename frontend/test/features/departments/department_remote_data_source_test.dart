import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/error/result.dart';
import 'package:zylu_ems/core/network/api_error_mapper.dart';
import 'package:zylu_ems/features/departments/data/datasources/department_remote_data_source.dart';
import 'package:zylu_ems/features/departments/data/repositories/department_repository_impl.dart';

class _Dio extends Mock implements Dio {}

Response<Map<String, dynamic>> _page(int page, int lastPage, List<int> ids) => Response(
      requestOptions: RequestOptions(path: 'departments'),
      statusCode: 200,
      data: {
        'data': [for (final id in ids) {'id': id, 'name': 'Department $id'}],
        'meta': {'pagination': {'current_page': page, 'last_page': lastPage, 'per_page': 100, 'total': 0}},
      },
    );

void main() {
  late _Dio dio;
  late DepartmentRepositoryImpl repository;

  setUp(() {
    dio = _Dio();
    repository = DepartmentRepositoryImpl(DepartmentRemoteDataSource(dio, const ApiErrorMapper()));
  });

  void stubPage(int page, Response<Map<String, dynamic>> response) => when(
        () => dio.get<Map<String, dynamic>>('departments', queryParameters: {'per_page': 100, 'sort': 'name', 'page': page}),
      ).thenAnswer((_) async => response);

  test('a single page makes a single request', () async {
    stubPage(1, _page(1, 1, [1, 2, 3]));

    final result = await repository.getAll() as Success;

    expect(result.value, hasLength(3));
    verify(() => dio.get<Map<String, dynamic>>(any(), queryParameters: any(named: 'queryParameters'))).called(1);
  });

  test('150 departments over two pages are merged in order and de-duplicated (AC-48)', () async {
    stubPage(1, _page(1, 2, List.generate(100, (i) => i + 1)));
    stubPage(2, _page(2, 2, [100, ...List.generate(50, (i) => i + 101)]));

    final departments = (await repository.getAll() as Success).value as List;

    expect(departments, hasLength(150));
    expect(departments.first.id, 1);
    expect(departments.last.id, 150);
  });

  test('a failure on page 2 is a failure, not a partial list', () async {
    stubPage(1, _page(1, 2, [1]));
    when(() => dio.get<Map<String, dynamic>>('departments', queryParameters: {'per_page': 100, 'sort': 'name', 'page': 2}))
        .thenThrow(DioException(requestOptions: RequestOptions(), type: DioExceptionType.connectionError));

    expect((await repository.getAll() as FailureResult).failure, isA<NetworkFailure>());
  });

  test('more than 20 pages is an explicit failure, never truncated', () async {
    for (var page = 1; page <= 20; page++) {
      stubPage(page, _page(page, 21, [page]));
    }

    expect((await repository.getAll() as FailureResult).failure, isA<DepartmentListTooLargeFailure>());
  });
}
