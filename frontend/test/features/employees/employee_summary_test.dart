import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/exceptions.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/error/result.dart';
import 'package:zylu_ems/core/pagination/page.dart';
import 'package:zylu_ems/features/employees/data/datasources/employee_remote_data_source.dart';
import 'package:zylu_ems/features/employees/data/models/employee_model.dart';
import 'package:zylu_ems/features/employees/data/repositories/employee_repository_impl.dart';
import 'package:zylu_ems/features/employees/domain/entities/employee_query.dart';
import 'package:zylu_ems/features/employees/domain/entities/employee_summary.dart';
import 'package:zylu_ems/features/employees/domain/entities/employment_status.dart';
import 'package:zylu_ems/features/employees/domain/repositories/employee_repository.dart';
import 'package:zylu_ems/features/employees/domain/usecases/get_employee_summary.dart';
import 'package:zylu_ems/features/employees/presentation/bloc/employee_summary/employee_summary_bloc.dart';

class _Remote extends Mock implements EmployeeRemoteDataSource {}

class _Repository extends Mock implements EmployeeRepository {}

const _summary = EmployeeSummary(total: 68, active: 54, inactive: 14, longService: 34);

void main() {
  setUpAll(() => registerFallbackValue(const EmployeeQuery()));

  group('EmployeeRepositoryImpl.getSummary', () {
    late _Remote remote;

    setUp(() => remote = _Remote());

    PageMeta meta(int total) => PageMeta(currentPage: 1, lastPage: total, perPage: 1, total: total);

    test('combines four one-row requests; every figure is the API total (no device-side rule)', () async {
      when(() => remote.list(any(), page: any(named: 'page'), perPage: any(named: 'perPage'))).thenAnswer((invocation) async {
        final query = invocation.positionalArguments.first as EmployeeQuery;
        final total = query.highlightedOnly ? 34 : (query.status == EmploymentStatus.active ? 54 : (query.status == EmploymentStatus.inactive ? 14 : 68));
        return (<EmployeeModel>[], meta(total));
      });

      final result = await EmployeeRepositoryImpl(remote).getSummary();

      expect((result as Success<EmployeeSummary>).value, _summary);
      verify(() => remote.list(const EmployeeQuery(), page: 1, perPage: 1)).called(1);
      verify(() => remote.list(const EmployeeQuery(status: EmploymentStatus.active), page: 1, perPage: 1)).called(1);
      verify(() => remote.list(const EmployeeQuery(status: EmploymentStatus.inactive), page: 1, perPage: 1)).called(1);
      verify(() => remote.list(const EmployeeQuery(highlightedOnly: true), page: 1, perPage: 1)).called(1);
    });

    test('a failure in any request fails the whole summary', () async {
      when(() => remote.list(any(), page: any(named: 'page'), perPage: any(named: 'perPage'))).thenThrow(const NetworkException());

      final result = await EmployeeRepositoryImpl(remote).getSummary();

      expect((result as FailureResult<EmployeeSummary>).failure, isA<NetworkFailure>());
    });
  });

  group('EmployeeSummaryBloc', () {
    late _Repository repository;

    setUp(() => repository = _Repository());

    blocTest<EmployeeSummaryBloc, EmployeeSummaryState>(
      'loads the headline figures',
      setUp: () => when(() => repository.getSummary()).thenAnswer((_) async => const Success(_summary)),
      build: () => EmployeeSummaryBloc(GetEmployeeSummary(repository)),
      act: (bloc) => bloc.add(const EmployeeSummaryRequested()),
      expect: () => [const EmployeeSummaryState(status: EmployeeSummaryStatus.loaded, summary: _summary)],
    );

    blocTest<EmployeeSummaryBloc, EmployeeSummaryState>(
      'a failed refresh keeps showing the last figures',
      setUp: () {
        var calls = 0;
        when(() => repository.getSummary()).thenAnswer((_) async => ++calls == 1 ? const Success(_summary) : const FailureResult(NetworkFailure()));
      },
      build: () => EmployeeSummaryBloc(GetEmployeeSummary(repository)),
      act: (bloc) async {
        bloc.add(const EmployeeSummaryRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const EmployeeSummaryRequested());
      },
      expect: () => [
        const EmployeeSummaryState(status: EmployeeSummaryStatus.loaded, summary: _summary),
        const EmployeeSummaryState(status: EmployeeSummaryStatus.failure, summary: _summary, failure: NetworkFailure()),
      ],
    );
  });
}
