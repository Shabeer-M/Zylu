import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:zylu_ems/core/error/failure.dart';
import 'package:zylu_ems/core/error/result.dart';
import 'package:zylu_ems/features/employees/data/models/employee_draft_model.dart';
import 'package:zylu_ems/features/employees/domain/entities/employee.dart';
import 'package:zylu_ems/features/employees/domain/entities/employee_draft.dart';
import 'package:zylu_ems/features/employees/domain/entities/employment_status.dart';
import 'package:zylu_ems/features/employees/domain/repositories/employee_repository.dart';
import 'package:zylu_ems/features/employees/domain/usecases/create_employee.dart';
import 'package:zylu_ems/features/employees/domain/usecases/delete_employee.dart';
import 'package:zylu_ems/features/employees/domain/usecases/get_employee.dart';
import 'package:zylu_ems/features/employees/domain/usecases/update_employee.dart';
import 'package:zylu_ems/features/employees/presentation/bloc/employee_detail/employee_detail_bloc.dart';
import 'package:zylu_ems/features/employees/presentation/bloc/employee_form/employee_form_bloc.dart';

import '../../helpers/fixtures.dart';

class _Repository extends Mock implements EmployeeRepository {}

final _draft = EmployeeDraft(
  employeeCode: 'ZYL-0100',
  firstName: 'Ananya',
  lastName: 'Rao',
  email: 'ananya@example.com',
  phone: null,
  designation: 'Engineer',
  departmentId: 3,
  joiningDate: DateTime.utc(2021, 11, 30),
  status: EmploymentStatus.active,
);

void main() {
  setUpAll(() => registerFallbackValue(_draft));

  late _Repository repository;

  setUp(() => repository = _Repository());

  test('the draft serialises to the API field names and YYYY-MM-DD', () {
    expect(EmployeeDraftModel(_draft).toJson(), {
      'employee_code': 'ZYL-0100',
      'first_name': 'Ananya',
      'last_name': 'Rao',
      'email': 'ananya@example.com',
      'phone': null,
      'designation': 'Engineer',
      'department_id': 3,
      'joining_date': '2021-11-30',
      'status': 'active',
    });
  });

  group('EmployeeDetailBloc', () {
    EmployeeDetailBloc build() => EmployeeDetailBloc(GetEmployee(repository), DeleteEmployee(repository), employeeId: 7);

    blocTest<EmployeeDetailBloc, EmployeeDetailState>(
      'loads the employee',
      setUp: () => when(() => repository.getEmployee(7)).thenAnswer((_) async => Success<Employee>(employee(7))),
      build: build,
      act: (bloc) => bloc.add(const EmployeeDetailRequested()),
      expect: () => [const EmployeeDetailState(), EmployeeDetailState(status: EmployeeDetailStatus.loaded, employee: employee(7))],
    );

    blocTest<EmployeeDetailBloc, EmployeeDetailState>(
      'an unknown employee is not found',
      setUp: () => when(() => repository.getEmployee(7)).thenAnswer((_) async => const FailureResult<Employee>(NotFoundFailure())),
      build: build,
      act: (bloc) => bloc.add(const EmployeeDetailRequested()),
      skip: 1,
      expect: () => [const EmployeeDetailState(status: EmployeeDetailStatus.notFound, failure: NotFoundFailure())],
    );

    blocTest<EmployeeDetailBloc, EmployeeDetailState>(
      'delete succeeds',
      setUp: () => when(() => repository.deleteEmployee(7)).thenAnswer((_) async => const Success<void>(null)),
      build: build,
      seed: () => EmployeeDetailState(status: EmployeeDetailStatus.loaded, employee: employee(7)),
      act: (bloc) => bloc.add(const EmployeeDeleteConfirmed()),
      expect: () => [
        EmployeeDetailState(status: EmployeeDetailStatus.deleting, employee: employee(7)),
        EmployeeDetailState(status: EmployeeDetailStatus.deleted, employee: employee(7)),
      ],
    );

    blocTest<EmployeeDetailBloc, EmployeeDetailState>(
      'a failed delete keeps the employee and reports the failure',
      setUp: () => when(() => repository.deleteEmployee(7)).thenAnswer((_) async => const FailureResult<void>(NetworkFailure())),
      build: build,
      seed: () => EmployeeDetailState(status: EmployeeDetailStatus.loaded, employee: employee(7)),
      act: (bloc) => bloc.add(const EmployeeDeleteConfirmed()),
      skip: 1,
      expect: () => [EmployeeDetailState(status: EmployeeDetailStatus.loaded, employee: employee(7), deleteFailure: const NetworkFailure())],
    );
  });

  group('EmployeeFormBloc', () {
    EmployeeFormBloc build({int? id}) => EmployeeFormBloc(GetEmployee(repository), CreateEmployee(repository), UpdateEmployee(repository), employeeId: id);

    blocTest<EmployeeFormBloc, EmployeeFormState>(
      'create succeeds',
      setUp: () => when(() => repository.createEmployee(_draft)).thenAnswer((_) async => Success<Employee>(employee(1))),
      build: build,
      act: (bloc) => bloc.add(EmployeeFormSubmitted(_draft)),
      expect: () => [
        const EmployeeFormState(status: EmployeeFormStatus.submitting),
        EmployeeFormState(status: EmployeeFormStatus.success, saved: employee(1)),
      ],
    );

    blocTest<EmployeeFormBloc, EmployeeFormState>(
      '422 maps to field errors (FF-09)',
      setUp: () => when(() => repository.createEmployee(any())).thenAnswer((_) async => const FailureResult<Employee>(ValidationFailure(
            'The given data was invalid.',
            fieldErrors: {'email': ['The email has already been taken.']},
          ))),
      build: build,
      act: (bloc) => bloc.add(EmployeeFormSubmitted(_draft)),
      skip: 1,
      expect: () => [
        isA<EmployeeFormState>()
            .having((s) => s.status, 'status', EmployeeFormStatus.ready)
            .having((s) => s.fieldErrors['email'], 'email errors', ['The email has already been taken.']),
      ],
    );

    blocTest<EmployeeFormBloc, EmployeeFormState>(
      'edit loads the employee, then updates it',
      setUp: () {
        when(() => repository.getEmployee(5)).thenAnswer((_) async => Success<Employee>(employee(5)));
        when(() => repository.updateEmployee(5, _draft)).thenAnswer((_) async => Success<Employee>(employee(5)));
      },
      build: () => build(id: 5),
      act: (bloc) async {
        bloc.add(const EmployeeFormStarted());
        await Future<void>.delayed(Duration.zero);
        bloc.add(EmployeeFormSubmitted(_draft));
      },
      expect: () => [
        const EmployeeFormState(status: EmployeeFormStatus.loading),
        EmployeeFormState(initial: employee(5)),
        EmployeeFormState(status: EmployeeFormStatus.submitting, initial: employee(5)),
        EmployeeFormState(status: EmployeeFormStatus.success, initial: employee(5), saved: employee(5)),
      ],
    );
  });
}
