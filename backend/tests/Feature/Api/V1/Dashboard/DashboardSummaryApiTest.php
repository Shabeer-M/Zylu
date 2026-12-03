<?php

namespace Tests\Feature\Api\V1\Dashboard;

use App\Application\Shared\BusinessDate;
use App\Domain\Shared\Time\Clock;
use App\Infrastructure\Persistence\Models\DepartmentModel;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use App\Infrastructure\Persistence\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\Test;
use Tests\Support\Clock\FixedClock;
use Tests\TestCase;

/** API_SPECIFICATION §10: GET /dashboard/summary. */
class DashboardSummaryApiTest extends TestCase
{
    use RefreshDatabase;

    private const URL = '/api/v1/dashboard/summary';

    protected function setUp(): void
    {
        parent::setUp();

        // Business date 2026-12-01: the highlight cutoff is joining_date < 2021-12-01.
        $this->app->instance(Clock::class, FixedClock::on('2026-12-01'));
        $this->app->forgetInstance(BusinessDate::class);
    }

    private function signIn(): void
    {
        Sanctum::actingAs(User::factory()->create());
    }

    #[Test]
    public function it_requires_authentication(): void
    {
        $this->getJson(self::URL)->assertUnauthorized()->assertExactJson(['message' => 'Unauthenticated.', 'code' => 'UNAUTHENTICATED']);
    }

    #[Test]
    public function an_empty_system_returns_zeros_and_no_recent_employees(): void
    {
        $this->signIn();

        $this->getJson(self::URL)->assertOk()->assertExactJson([
            'data' => [
                'employees' => ['total' => 0, 'active' => 0, 'inactive' => 0, 'long_service' => 0],
                'departments' => ['total' => 0],
                'recent_employees' => [],
            ],
            'meta' => ['as_of' => '2026-12-01'],
        ]);
    }

    #[Test]
    public function counts_come_from_the_backend_highlight_rule_with_strict_five_year_boundaries(): void
    {
        $this->signIn();
        $department = DepartmentModel::factory()->create();
        $make = fn (string $date, bool $active) => EmployeeModel::factory()->forDepartment($department)->joinedOn($date)->{$active ? 'active' : 'inactive'}()->create();

        $make('2021-11-30', true);   // 5 years and 1 day: highlighted
        $make('2021-12-01', true);   // exactly 5 years: NOT highlighted (strictly more than five)
        $make('2015-01-01', true);   // long service: highlighted
        $make('2010-01-01', false);  // inactive: never highlighted
        $make('2026-11-01', true);   // new joiner
        DepartmentModel::factory()->create();

        $response = $this->getJson(self::URL)->assertOk();

        $response->assertJsonPath('data.employees', ['total' => 5, 'active' => 4, 'inactive' => 1, 'long_service' => 2]);
        $response->assertJsonPath('data.departments.total', 2);
        $response->assertJsonPath('meta.as_of', '2026-12-01');

        // The dashboard and the list endpoint can never disagree about the highlight rule.
        $this->assertSame(
            $response->json('data.employees.long_service'),
            $this->getJson('/api/v1/employees?highlighted=true')->json('meta.pagination.total'),
        );
    }

    #[Test]
    public function recent_employees_are_the_five_newest_joiners_with_derived_fields(): void
    {
        $this->signIn();
        $department = DepartmentModel::factory()->create(['name' => 'Engineering']);
        foreach (['2026-01-01', '2026-03-01', '2026-05-01', '2026-07-01', '2026-09-01', '2026-11-01', '2019-01-01'] as $date) {
            EmployeeModel::factory()->forDepartment($department)->joinedOn($date)->active()->create();
        }

        $recent = $this->getJson(self::URL)->assertOk()->json('data.recent_employees');

        $this->assertCount(5, $recent);
        $this->assertSame(['2026-11-01', '2026-09-01', '2026-07-01', '2026-05-01', '2026-03-01'], array_column($recent, 'joining_date'));
        $this->assertSame('Engineering', $recent[0]['department']['name']);
        $this->assertFalse($recent[0]['is_highlighted']);
        $this->assertSame(0, $recent[0]['years_of_service']);
        $this->assertSame(['id', 'employee_code', 'first_name', 'last_name', 'full_name', 'email', 'phone', 'designation', 'department', 'joining_date', 'status', 'years_of_service', 'is_highlighted', 'created_at', 'updated_at'], array_keys($recent[0]));
    }

    #[Test]
    public function the_number_of_queries_does_not_grow_with_the_amount_of_data(): void
    {
        $this->signIn();
        $department = DepartmentModel::factory()->create();

        EmployeeModel::factory()->count(2)->forDepartment($department)->create();
        $few = $this->countQueries();

        EmployeeModel::factory()->count(40)->forDepartment($department)->create();
        DepartmentModel::factory()->count(5)->create();
        $many = $this->countQueries();

        $this->assertSame($few, $many, 'The dashboard must not issue per-row queries (N+1).');
        $this->assertLessThanOrEqual(8, $many, 'Five counts plus one short page and its department lookup.');
    }

    private function countQueries(): int
    {
        // Authentication is resolved before the controller; warm it so only the summary is measured.
        $this->getJson(self::URL)->assertOk();
        DB::flushQueryLog();
        DB::enableQueryLog();
        $this->getJson(self::URL)->assertOk();
        $queries = DB::getQueryLog();
        DB::disableQueryLog();

        // Only the summary's own reads: rate-limiter cache bookkeeping is not part of the use case.
        return count(array_filter($queries, fn (array $query): bool => preg_match('/\\b(employees|departments)\\b/', $query['query']) === 1));
    }
}
