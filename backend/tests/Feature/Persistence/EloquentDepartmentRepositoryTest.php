<?php

namespace Tests\Feature\Persistence;

use App\Domain\Department\Entities\Department;
use App\Domain\Department\Enums\DepartmentSort;
use App\Domain\Department\Exceptions\DepartmentHasEmployees;
use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Department\Exceptions\DuplicateDepartment;
use App\Domain\Department\Repositories\DepartmentRepository;
use App\Domain\Department\ValueObjects\DepartmentCriteria;
use App\Domain\Department\ValueObjects\DepartmentSummary;
use App\Domain\Shared\Pagination\PageRequest;
use App\Infrastructure\Persistence\Models\DepartmentModel;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use App\Infrastructure\Persistence\Repositories\EloquentDepartmentRepository;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

class EloquentDepartmentRepositoryTest extends TestCase
{
    use RefreshDatabase;

    private DepartmentRepository $repository;

    protected function setUp(): void
    {
        parent::setUp();

        $this->repository = $this->app->make(DepartmentRepository::class);
    }

    #[Test]
    public function the_container_binds_the_eloquent_adapter(): void
    {
        $this->assertInstanceOf(EloquentDepartmentRepository::class, $this->repository);
    }

    #[Test]
    public function it_creates_finds_and_summarises_a_department(): void
    {
        $created = $this->repository->create(new Department(null, 'Engineering', 'Product engineering.'));
        $id = (int) $created->id();
        EmployeeModel::factory()->count(2)->create(['department_id' => $id]);

        $found = $this->repository->findById($id);
        $summary = $this->repository->findSummaryById($id);

        $this->assertNotNull($found);
        $this->assertSame('Engineering', $found->name());
        $this->assertSame('Product engineering.', $found->description());
        $this->assertSame('UTC', $found->createdAt()?->getTimezone()->getName());
        $this->assertNotNull($summary);
        $this->assertSame(2, $summary->employeesCount, 'employees_count is computed by SQL (D3).');
        $this->assertNull($this->repository->findById(987_654));
        $this->assertNull($this->repository->findSummaryById(987_654));
    }

    #[Test]
    public function it_updates_a_department(): void
    {
        $created = $this->repository->create(new Department(null, 'Engineering', null));

        $updated = $this->repository->update(new Department($created->id(), 'Platform Engineering', 'Infra and tooling.'));

        $this->assertSame('Platform Engineering', $updated->name());
        $this->assertSame('Infra and tooling.', $updated->description());
    }

    #[Test]
    public function updating_an_unknown_department_throws_not_found(): void
    {
        $this->expectException(DepartmentNotFound::class);

        $this->repository->update(new Department(987_654, 'Ghost', null));
    }

    #[Test]
    public function a_duplicate_name_becomes_a_duplicate_department_exception(): void
    {
        $this->repository->create(new Department(null, 'Engineering', null));

        $this->expectException(DuplicateDepartment::class);

        $this->repository->create(new Department(null, 'ENGINEERING', null));
    }

    #[Test]
    public function renaming_onto_an_existing_name_is_a_duplicate(): void
    {
        $this->repository->create(new Department(null, 'Engineering', null));
        $design = $this->repository->create(new Department(null, 'Design', null));

        $this->expectException(DuplicateDepartment::class);

        $this->repository->update(new Department($design->id(), 'engineering', null));
    }

    #[Test]
    public function an_empty_department_can_be_deleted(): void
    {
        $created = $this->repository->create(new Department(null, 'Design', null));

        $this->repository->delete((int) $created->id());

        $this->assertNull($this->repository->findById((int) $created->id()));
    }

    #[Test]
    public function deleting_a_department_with_employees_is_refused_and_keeps_it(): void
    {
        $department = DepartmentModel::factory()->create();
        EmployeeModel::factory()->forDepartment($department)->create();

        try {
            $this->repository->delete($department->id);
            $this->fail('A department with employees was deleted.');
        } catch (DepartmentHasEmployees $exception) {
            $this->assertSame($department->id, $exception->departmentId);
        }

        $this->assertNotNull($this->repository->findById($department->id));
        $this->assertSame(1, DB::table('employees')->where('department_id', $department->id)->count());
    }

    #[Test]
    public function deleting_an_unknown_department_throws_not_found(): void
    {
        $this->expectException(DepartmentNotFound::class);

        $this->repository->delete(987_654);
    }

    #[Test]
    public function name_existence_checks_are_case_insensitive_and_can_exclude_itself(): void
    {
        $created = $this->repository->create(new Department(null, 'Engineering', null));

        $this->assertTrue($this->repository->existsByName('engineering'));
        $this->assertFalse($this->repository->existsByName('Engineering', exceptId: $created->id()));
        $this->assertFalse($this->repository->existsByName('Design'));
    }

    #[Test]
    public function the_list_carries_employee_counts_and_searches_by_name(): void
    {
        $engineering = DepartmentModel::factory()->create(['name' => 'Engineering']);
        $design = DepartmentModel::factory()->create(['name' => 'Product Design']);
        DepartmentModel::factory()->create(['name' => '100% Remote']);
        EmployeeModel::factory()->count(3)->forDepartment($engineering)->create();
        EmployeeModel::factory()->count(1)->forDepartment($design)->create();

        $all = $this->repository->paginate(new DepartmentCriteria, new PageRequest(1, 50));
        $counts = [];
        foreach ($all->items as $summary) {
            $counts[$summary->department->name()] = $summary->employeesCount;
        }

        $this->assertSame(['100% Remote' => 0, 'Engineering' => 3, 'Product Design' => 1], $counts);
        $this->assertSame(['Product Design'], $this->names(new DepartmentCriteria(search: 'design')));
        $this->assertSame(['100% Remote'], $this->names(new DepartmentCriteria(search: '%')), 'Wildcards match literally.');
    }

    /**
     * @return array<string, array{0: DepartmentSort, 1: list<string>}>
     */
    public static function sorts(): array
    {
        return [
            'name' => [DepartmentSort::Name, ['Alpha', 'Beta', 'Gamma']],
            '-name' => [DepartmentSort::NameDesc, ['Gamma', 'Beta', 'Alpha']],
            'created_at' => [DepartmentSort::CreatedAt, ['Beta', 'Gamma', 'Alpha']],
            '-created_at' => [DepartmentSort::CreatedAtDesc, ['Alpha', 'Gamma', 'Beta']],
        ];
    }

    /**
     * @param  list<string>  $expected
     */
    #[Test]
    #[DataProvider('sorts')]
    public function every_whitelisted_sort_orders_correctly(DepartmentSort $sort, array $expected): void
    {
        DepartmentModel::factory()->create(['name' => 'Beta', 'created_at' => '2026-01-01 00:00:00']);
        DepartmentModel::factory()->create(['name' => 'Gamma', 'created_at' => '2026-02-01 00:00:00']);
        DepartmentModel::factory()->create(['name' => 'Alpha', 'created_at' => '2026-03-01 00:00:00']);

        $this->assertSame($expected, $this->names(new DepartmentCriteria(sort: $sort)));
    }

    #[Test]
    public function departments_created_at_the_same_instant_are_ordered_by_id(): void
    {
        $ids = [];
        foreach (['Delta', 'Alpha', 'Charlie', 'Bravo'] as $name) {
            $ids[] = DepartmentModel::factory()->create(['name' => $name, 'created_at' => '2026-01-01 00:00:00'])->id;
        }

        $first = $this->repository->paginate(new DepartmentCriteria(sort: DepartmentSort::CreatedAt), new PageRequest(1, 2));
        $second = $this->repository->paginate(new DepartmentCriteria(sort: DepartmentSort::CreatedAt), new PageRequest(2, 2));

        $this->assertSame($ids, array_map(fn (DepartmentSummary $s) => $s->department->id(), [...$first->items, ...$second->items]));
        $this->assertSame(4, $first->total);
    }

    #[Test]
    public function every_sort_ends_with_the_unique_id_tie_breaker(): void
    {
        foreach (DepartmentSort::cases() as $sort) {
            DB::flushQueryLog();
            DB::enableQueryLog();
            $this->repository->paginate(new DepartmentCriteria(sort: $sort), new PageRequest(1, 15));
            $pageQuery = (string) collect(DB::getQueryLog())->pluck('query')->first(fn (string $sql) => str_contains($sql, 'order by'));
            DB::disableQueryLog();

            $this->assertMatchesRegularExpression('/order by .*`id` asc limit/i', $pageQuery, "Sort {$sort->value} lacks the id tie-breaker.");
        }
    }

    #[Test]
    public function count_matches_the_search_without_paging(): void
    {
        DepartmentModel::factory()->create(['name' => 'Engineering']);
        DepartmentModel::factory()->create(['name' => 'Design']);
        DepartmentModel::factory()->create(['name' => 'Finance']);

        $this->assertSame(3, $this->repository->count(new DepartmentCriteria));
        $this->assertSame(1, $this->repository->count(new DepartmentCriteria(search: 'eng')));
        $this->assertSame(0, $this->repository->count(new DepartmentCriteria(search: 'zzz')));
        $this->assertSame($this->repository->paginate(new DepartmentCriteria(search: 'e'), new PageRequest(1, 1))->total, $this->repository->count(new DepartmentCriteria(search: 'e')));
    }

    /**
     * @return list<string>
     */
    private function names(DepartmentCriteria $criteria): array
    {
        return array_map(fn (DepartmentSummary $s) => $s->department->name(), $this->repository->paginate($criteria, new PageRequest(1, 50))->items);
    }
}
