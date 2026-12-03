<?php

namespace Tests\Feature\Persistence;

use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Employee\Entities\Employee;
use App\Domain\Employee\Enums\EmployeeSort;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Employee\Exceptions\DuplicateEmployee;
use App\Domain\Employee\Exceptions\EmployeeNotFound;
use App\Domain\Employee\Repositories\EmployeeRepository;
use App\Domain\Employee\Services\LongServiceHighlightPolicy;
use App\Domain\Employee\ValueObjects\DepartmentRef;
use App\Domain\Employee\ValueObjects\EmployeeCriteria;
use App\Domain\Employee\ValueObjects\HighlightFilter;
use App\Domain\Shared\Pagination\PageRequest;
use App\Domain\Shared\Time\CalendarDate;
use App\Infrastructure\Persistence\Models\DepartmentModel;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use App\Infrastructure\Persistence\Repositories\EloquentEmployeeRepository;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

class EloquentEmployeeRepositoryTest extends TestCase
{
    use RefreshDatabase;

    private EmployeeRepository $repository;

    private DepartmentModel $engineering;

    protected function setUp(): void
    {
        parent::setUp();

        $this->repository = $this->app->make(EmployeeRepository::class);
        $this->engineering = DepartmentModel::factory()->create(['name' => 'Engineering']);
    }

    #[Test]
    public function the_container_binds_the_eloquent_adapter(): void
    {
        $this->assertInstanceOf(EloquentEmployeeRepository::class, $this->repository);
    }

    #[Test]
    public function count_equals_the_paginated_total_for_status_and_highlight_filters(): void
    {
        EmployeeModel::factory()->forDepartment($this->engineering)->active()->joinedOn('2015-01-01')->create();
        EmployeeModel::factory()->forDepartment($this->engineering)->active()->joinedOn('2026-06-01')->create();
        EmployeeModel::factory()->forDepartment($this->engineering)->inactive()->joinedOn('2010-01-01')->create();
        $cutoff = CalendarDate::fromString('2021-12-01');

        $cases = [
            new EmployeeCriteria,
            new EmployeeCriteria(status: EmploymentStatus::Active),
            new EmployeeCriteria(status: EmploymentStatus::Inactive),
            new EmployeeCriteria(highlight: new HighlightFilter(true, $cutoff)),
            new EmployeeCriteria(highlight: new HighlightFilter(false, $cutoff)),
            new EmployeeCriteria(departmentId: $this->engineering->id),
        ];

        foreach ($cases as $criteria) {
            $this->assertSame($this->repository->paginate($criteria, new PageRequest(1, 1))->total, $this->repository->count($criteria));
        }
        $this->assertSame(3, $this->repository->count(new EmployeeCriteria));
        $this->assertSame(1, $this->repository->count(new EmployeeCriteria(highlight: new HighlightFilter(true, $cutoff))));
    }

    #[Test]
    public function it_creates_an_employee_and_returns_the_persisted_entity(): void
    {
        $created = $this->repository->create($this->newEmployee(code: 'ZYL-0042', email: 'ananya.rao@example.com', joining: '2021-11-30', phone: '+91 98450 12345'));

        $this->assertNotNull($created->id());
        $this->assertSame('ZYL-0042', $created->employeeCode());
        $this->assertSame('Ananya', $created->firstName());
        $this->assertSame('+91 98450 12345', $created->phone());
        $this->assertTrue($created->department()->equals(new DepartmentRef($this->engineering->id, 'Engineering')));
        $this->assertSame('2021-11-30', $created->joiningDate()->toString());
        $this->assertSame(EmploymentStatus::Active, $created->status());
        $this->assertNotNull($created->createdAt());
        $this->assertSame('UTC', $created->createdAt()->getTimezone()->getName());
        $this->assertNotNull($created->updatedAt());
    }

    #[Test]
    public function an_unsaved_employee_must_not_carry_an_id(): void
    {
        $this->expectException(\LogicException::class);

        $this->repository->create(new Employee(7, 'ZYL-0007', 'A', 'B', 'a@example.com', null, 'Engineer', new DepartmentRef($this->engineering->id, 'Engineering'), CalendarDate::fromString('2020-01-01'), EmploymentStatus::Active));
    }

    #[Test]
    public function it_returns_null_for_an_unknown_id(): void
    {
        $this->assertNull($this->repository->findById(987_654));
    }

    #[Test]
    public function joining_dates_persist_as_plain_dates_including_leap_days(): void
    {
        foreach (['2020-02-29', '2024-02-29', '2000-02-29', '2025-12-31', '2026-01-01'] as $index => $date) {
            $created = $this->repository->create($this->newEmployee(code: "LEAP-{$index}", email: "leap{$index}@example.com", joining: $date));

            $this->assertSame($date, $created->joiningDate()->toString());
            $this->assertSame($date, $this->repository->findById((int) $created->id())?->joiningDate()->toString());
            $this->assertSame($date, DB::table('employees')->where('id', $created->id())->value('joining_date'), 'Stored as a DATE without time or timezone.');
        }
    }

    #[Test]
    public function the_employee_department_relationship_is_mapped_by_reference(): void
    {
        $design = DepartmentModel::factory()->create(['name' => 'Design']);
        $created = $this->repository->create($this->newEmployee(department: $design));

        $found = $this->repository->findById((int) $created->id());

        $this->assertNotNull($found);
        $this->assertSame($design->id, $found->department()->id);
        $this->assertSame('Design', $found->department()->name);
    }

    #[Test]
    public function it_updates_an_employee_including_department_and_status(): void
    {
        $design = DepartmentModel::factory()->create(['name' => 'Design']);
        $created = $this->repository->create($this->newEmployee(code: 'ZYL-0001'));

        $updated = $this->repository->update(new Employee(
            id: $created->id(),
            employeeCode: 'ZYL-0001',
            firstName: 'Ananya',
            lastName: 'Rao-Iyer',
            email: 'ananya.iyer@example.com',
            phone: null,
            designation: 'Staff Engineer',
            department: new DepartmentRef($design->id, 'Design'),
            joiningDate: CalendarDate::fromString('2020-02-29'),
            status: EmploymentStatus::Inactive,
        ));

        $this->assertSame('Rao-Iyer', $updated->lastName());
        $this->assertSame('ananya.iyer@example.com', $updated->email());
        $this->assertSame('Design', $updated->department()->name);
        $this->assertSame('2020-02-29', $updated->joiningDate()->toString());
        $this->assertSame(EmploymentStatus::Inactive, $updated->status());
    }

    #[Test]
    public function updating_an_unknown_employee_throws_not_found(): void
    {
        $this->expectException(EmployeeNotFound::class);

        $this->repository->update($this->newEmployee(id: 987_654));
    }

    #[Test]
    public function deleting_removes_the_row_permanently(): void
    {
        $created = $this->repository->create($this->newEmployee());
        $id = (int) $created->id();

        $this->repository->delete($id);

        $this->assertNull($this->repository->findById($id));
        $this->assertSame(0, DB::table('employees')->where('id', $id)->count(), 'Hard delete: no soft-deleted row remains (D4).');
        $this->assertSame(1, DepartmentModel::query()->whereKey($this->engineering->id)->count(), 'The department is untouched.');
    }

    #[Test]
    public function deleting_an_unknown_employee_throws_not_found(): void
    {
        $created = $this->repository->create($this->newEmployee());
        $this->repository->delete((int) $created->id());

        $this->expectException(EmployeeNotFound::class);

        $this->repository->delete((int) $created->id());
    }

    /**
     * @return array<string, array{0: string, 1: string, 2: string}>
     */
    public static function duplicates(): array
    {
        return [
            'same employee code' => ['ZYL-0001', 'other@example.com', DuplicateEmployee::FIELD_EMPLOYEE_CODE],
            'same email, different case' => ['ZYL-0002', 'Ananya@Example.com', DuplicateEmployee::FIELD_EMAIL],
        ];
    }

    #[Test]
    #[DataProvider('duplicates')]
    public function a_unique_constraint_violation_becomes_a_duplicate_employee_exception(string $code, string $email, string $field): void
    {
        $this->repository->create($this->newEmployee(code: 'ZYL-0001', email: 'ananya@example.com'));

        try {
            $this->repository->create($this->newEmployee(code: $code, email: $email));
            $this->fail('A duplicate was accepted.');
        } catch (DuplicateEmployee $exception) {
            $this->assertSame($field, $exception->field);
        }

        $this->assertSame(1, DB::table('employees')->count());
    }

    /**
     * PR #3 review, Finding 2: the violated index must come from the driver's own message, not from
     * SQL-bound values. Both traps put the email index name where a naive substring search finds it.
     *
     * @return array<string, array{0: string, 1: string, 2: string, 3: string}>
     */
    public static function misleadingDuplicates(): array
    {
        return [
            'email value contains the email index name' => ['ZYL-0001', 'ZYL-0001', 'employees_email_unique@example.com', 'Ananya'],
            'first name is the email index name' => ['ZYL-0001', 'ZYL-0001', 'second@example.com', 'employees_email_unique'],
        ];
    }

    #[Test]
    #[DataProvider('misleadingDuplicates')]
    public function a_duplicate_code_is_never_misread_as_a_duplicate_email(string $existingCode, string $newCode, string $newEmail, string $newFirstName): void
    {
        $this->repository->create($this->newEmployee(code: $existingCode, email: 'first@example.com'));

        try {
            $this->repository->create($this->newEmployee(code: $newCode, email: $newEmail, firstName: $newFirstName));
            $this->fail('A duplicate employee code was accepted.');
        } catch (DuplicateEmployee $exception) {
            $this->assertSame(DuplicateEmployee::FIELD_EMPLOYEE_CODE, $exception->field);
        }
    }

    #[Test]
    public function updating_into_another_employees_code_is_a_duplicate(): void
    {
        $this->repository->create($this->newEmployee(code: 'ZYL-0001', email: 'a@example.com'));
        $second = $this->repository->create($this->newEmployee(code: 'ZYL-0002', email: 'b@example.com'));

        $this->expectException(DuplicateEmployee::class);

        $this->repository->update($this->newEmployee(id: $second->id(), code: 'ZYL-0001', email: 'b@example.com'));
    }

    #[Test]
    public function a_missing_department_becomes_a_department_not_found_exception(): void
    {
        try {
            $this->repository->create($this->newEmployee(departmentId: 999_999));
            $this->fail('An employee was saved with a missing department.');
        } catch (DepartmentNotFound $exception) {
            $this->assertSame(999_999, $exception->departmentId);
        }
    }

    #[Test]
    public function existence_checks_can_exclude_the_employee_being_updated(): void
    {
        $created = $this->repository->create($this->newEmployee(code: 'ZYL-0001', email: 'ananya@example.com'));

        $this->assertTrue($this->repository->existsByEmployeeCode('ZYL-0001'));
        $this->assertTrue($this->repository->existsByEmployeeCode('zyl-0001'), 'Case-insensitive like the unique index.');
        $this->assertFalse($this->repository->existsByEmployeeCode('ZYL-0001', exceptId: $created->id()));
        $this->assertTrue($this->repository->existsByEmail('ANANYA@example.com'));
        $this->assertFalse($this->repository->existsByEmail('ananya@example.com', exceptId: $created->id()));
        $this->assertFalse($this->repository->existsByEmail('nobody@example.com'));
    }

    #[Test]
    public function it_counts_employees_per_department(): void
    {
        $design = DepartmentModel::factory()->create();
        EmployeeModel::factory()->count(3)->forDepartment($this->engineering)->create();
        EmployeeModel::factory()->count(2)->forDepartment($design)->create();

        $this->assertSame(3, $this->repository->countByDepartment($this->engineering->id));
        $this->assertSame(2, $this->repository->countByDepartment($design->id));
        $this->assertSame(0, $this->repository->countByDepartment(999_999));
    }

    #[Test]
    public function pagination_is_deterministic_with_a_unique_id_tie_breaker(): void
    {
        // Seven employees with identical names: only the id can order them.
        $ids = [];
        foreach (range(1, 7) as $i) {
            $ids[] = EmployeeModel::factory()->forDepartment($this->engineering)->create(['first_name' => 'Sam', 'last_name' => 'Lee'])->id;
        }

        $pages = [];
        foreach ([1, 2, 3] as $page) {
            $result = $this->repository->paginate(new EmployeeCriteria(sort: EmployeeSort::Name), new PageRequest($page, 3));
            $pages[] = array_map(fn (Employee $e) => $e->id(), $result->items);

            $this->assertSame(7, $result->total);
            $this->assertSame(3, $result->lastPage());
        }

        $this->assertSame([array_slice($ids, 0, 3), array_slice($ids, 3, 3), array_slice($ids, 6, 1)], $pages);
        $this->assertSame($pages, $this->pagesOf(new EmployeeCriteria(sort: EmployeeSort::Name), 3, 3), 'Repeat queries return the same pages.');
    }

    #[Test]
    public function every_sort_ends_with_the_unique_id_tie_breaker(): void
    {
        foreach (EmployeeSort::cases() as $sort) {
            DB::flushQueryLog();
            DB::enableQueryLog();
            $this->repository->paginate(new EmployeeCriteria(sort: $sort), new PageRequest(1, 15));
            $pageQuery = (string) collect(DB::getQueryLog())->pluck('query')->first(fn (string $sql) => str_contains($sql, 'order by'));
            DB::disableQueryLog();

            $this->assertMatchesRegularExpression('/order by .*`id` asc limit/i', $pageQuery, "Sort {$sort->value} lacks the id tie-breaker.");
        }
    }

    #[Test]
    public function a_page_beyond_the_last_is_empty_but_reports_the_total(): void
    {
        EmployeeModel::factory()->count(2)->forDepartment($this->engineering)->create();

        $result = $this->repository->paginate(new EmployeeCriteria, new PageRequest(5, 15));

        $this->assertSame([], $result->items);
        $this->assertSame(2, $result->total);
        $this->assertNull($result->from());
    }

    #[Test]
    public function status_and_department_filters_combine_with_and(): void
    {
        $design = DepartmentModel::factory()->create();
        $a = EmployeeModel::factory()->active()->forDepartment($this->engineering)->create();
        EmployeeModel::factory()->inactive()->forDepartment($this->engineering)->create();
        EmployeeModel::factory()->active()->forDepartment($design)->create();

        $result = $this->repository->paginate(
            new EmployeeCriteria(status: EmploymentStatus::Active, departmentId: $this->engineering->id),
            new PageRequest(1, 15),
        );

        $this->assertSame([$a->id], array_map(fn (Employee $e) => $e->id(), $result->items));
    }

    #[Test]
    public function the_highlighted_filter_applies_the_policy_cutoff_for_active_employees_only(): void
    {
        $policy = new LongServiceHighlightPolicy;
        $today = CalendarDate::fromString('2026-12-01');
        $cutoff = $policy->qualifyingJoinedBefore($today);

        $sixYears = EmployeeModel::factory()->active()->joinedOn('2020-12-01')->forDepartment($this->engineering)->create();
        $fivePlusOne = EmployeeModel::factory()->active()->joinedOn('2021-11-30')->forDepartment($this->engineering)->create();
        $exactlyFive = EmployeeModel::factory()->active()->joinedOn('2021-12-01')->forDepartment($this->engineering)->create();
        $inactiveEight = EmployeeModel::factory()->inactive()->joinedOn('2018-12-01')->forDepartment($this->engineering)->create();

        $highlighted = $this->idsMatching(new EmployeeCriteria(highlight: new HighlightFilter(true, $cutoff), sort: EmployeeSort::JoiningDate));
        $notHighlighted = $this->idsMatching(new EmployeeCriteria(highlight: new HighlightFilter(false, $cutoff), sort: EmployeeSort::JoiningDate));

        $this->assertSame([$sixYears->id, $fivePlusOne->id], $highlighted);
        $this->assertSame([$inactiveEight->id, $exactlyFive->id], $notHighlighted);
    }

    /**
     * @return array<string, array{0: string, 1: list<string>}>
     */
    public static function searches(): array
    {
        return [
            'first name' => ['ananya', ['A1']],
            'last name' => ['iyer', ['B2']],
            'combined first and last name' => ['Ananya Rao', ['A1']],
            'partial across the space' => ['nya R', ['A1']],
            'reverse order is not matched' => ['Rao Ananya', []],
            'email' => ['bharat.iyer@', ['B2']],
            'employee code' => ['C3', ['C3']],
            'case-insensitive' => ['RAO', ['A1']],
            'accent-insensitive' => ['jose', ['C3']],
            'whitespace is normalised' => ['  Ananya   Rao ', ['A1']],
            'literal percent' => ['%', ['P4']],
            'literal underscore' => ['_', ['U5']],
            'literal escape character' => ['!', ['X6']],
        ];
    }

    /**
     * @param  list<string>  $expectedCodes
     */
    #[Test]
    #[DataProvider('searches')]
    public function search_matches_names_combined_name_email_and_code(string $term, array $expectedCodes): void
    {
        $make = fn (string $code, string $first, string $last, string $email) => EmployeeModel::factory()->forDepartment($this->engineering)
            ->create(['employee_code' => $code, 'first_name' => $first, 'last_name' => $last, 'email' => $email]);

        $make('A1', 'Ananya', 'Rao', 'ananya.rao@example.com');
        $make('B2', 'Bharat', 'Iyer', 'bharat.iyer@example.com');
        $make('C3', 'José', 'Fernandes', 'jf@example.com');
        $make('P4', 'Percy', '100%Sure', 'p4@example.com');
        $make('U5', 'Uma', 'Under_Score', 'u5@example.com');
        $make('X6', 'Xavier', 'Bang!', 'x6@example.com');

        $result = $this->repository->paginate(new EmployeeCriteria(search: $term, sort: EmployeeSort::EmployeeCode), new PageRequest(1, 50));

        $this->assertSame($expectedCodes, array_map(fn (Employee $e) => $e->employeeCode(), $result->items));
    }

    /**
     * @return array<string, array{0: EmployeeSort, 1: list<string>}>
     */
    public static function sorts(): array
    {
        return [
            'name (last, first)' => [EmployeeSort::Name, ['S2', 'S3', 'S1']],
            '-name' => [EmployeeSort::NameDesc, ['S1', 'S3', 'S2']],
            'joining_date' => [EmployeeSort::JoiningDate, ['S3', 'S1', 'S2']],
            '-joining_date' => [EmployeeSort::JoiningDateDesc, ['S2', 'S1', 'S3']],
            'employee_code' => [EmployeeSort::EmployeeCode, ['S1', 'S2', 'S3']],
            '-employee_code' => [EmployeeSort::EmployeeCodeDesc, ['S3', 'S2', 'S1']],
            'created_at' => [EmployeeSort::CreatedAt, ['S2', 'S1', 'S3']],
            '-created_at' => [EmployeeSort::CreatedAtDesc, ['S3', 'S1', 'S2']],
        ];
    }

    /**
     * @param  list<string>  $expectedCodes
     */
    #[Test]
    #[DataProvider('sorts')]
    public function every_whitelisted_sort_orders_correctly(EmployeeSort $sort, array $expectedCodes): void
    {
        EmployeeModel::factory()->forDepartment($this->engineering)->create(['employee_code' => 'S2', 'first_name' => 'Asha', 'last_name' => 'Bose', 'joining_date' => '2024-05-01', 'created_at' => '2026-01-01 00:00:00']);
        EmployeeModel::factory()->forDepartment($this->engineering)->create(['employee_code' => 'S1', 'first_name' => 'Zoya', 'last_name' => 'Zaidi', 'joining_date' => '2019-03-01', 'created_at' => '2026-02-01 00:00:00']);
        EmployeeModel::factory()->forDepartment($this->engineering)->create(['employee_code' => 'S3', 'first_name' => 'Dev', 'last_name' => 'Bose', 'joining_date' => '2015-07-15', 'created_at' => '2026-03-01 00:00:00']);

        $result = $this->repository->paginate(new EmployeeCriteria(sort: $sort), new PageRequest(1, 15));

        $this->assertSame($expectedCodes, array_map(fn (Employee $e) => $e->employeeCode(), $result->items));
    }

    #[Test]
    public function a_page_of_employees_loads_departments_without_n_plus_one_queries(): void
    {
        foreach (range(1, 5) as $ignored) {
            EmployeeModel::factory()->forDepartment(DepartmentModel::factory()->create())->create();
        }

        DB::flushQueryLog();
        DB::enableQueryLog();
        $result = $this->repository->paginate(new EmployeeCriteria, new PageRequest(1, 15));
        $queries = count(DB::getQueryLog());
        DB::disableQueryLog();

        $this->assertCount(5, $result->items);
        $this->assertLessThanOrEqual(3, $queries, 'count + page + one eager department query, regardless of page size.');
    }

    private function newEmployee(
        ?int $id = null,
        string $code = 'ZYL-0001',
        string $email = 'ananya@example.com',
        string $joining = '2021-11-30',
        ?string $phone = null,
        ?DepartmentModel $department = null,
        ?int $departmentId = null,
        string $firstName = 'Ananya',
    ): Employee {
        $department ??= $this->engineering;

        return new Employee(
            id: $id,
            employeeCode: $code,
            firstName: $firstName,
            lastName: 'Rao',
            email: $email,
            phone: $phone,
            designation: 'Engineer',
            department: new DepartmentRef($departmentId ?? $department->id, $department->name),
            joiningDate: CalendarDate::fromString($joining),
            status: EmploymentStatus::Active,
        );
    }

    /**
     * @return list<int|null>
     */
    private function idsMatching(EmployeeCriteria $criteria): array
    {
        return array_map(fn (Employee $e) => $e->id(), $this->repository->paginate($criteria, new PageRequest(1, 100))->items);
    }

    /**
     * @return list<list<int|null>>
     */
    private function pagesOf(EmployeeCriteria $criteria, int $perPage, int $pages): array
    {
        $result = [];
        foreach (range(1, $pages) as $page) {
            $result[] = array_map(fn (Employee $e) => $e->id(), $this->repository->paginate($criteria, new PageRequest($page, $perPage))->items);
        }

        return $result;
    }
}
