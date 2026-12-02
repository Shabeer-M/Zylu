<?php

namespace Tests\Feature\Api\V1\Employees;

use App\Application\Shared\BusinessDate;
use App\Domain\Shared\Time\Clock;
use App\Infrastructure\Persistence\Models\DepartmentModel;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use App\Infrastructure\Persistence\Models\User;
use App\Infrastructure\Providers\DomainServiceProvider;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Tests\Support\Clock\FixedClock;
use Tests\TestCase;

/** API_SPECIFICATION §5 (M6), with the business date fixed at 2026-12-01 (Asia/Kolkata). */
class EmployeeApiTest extends TestCase
{
    use RefreshDatabase;

    private DepartmentModel $engineering;

    protected function setUp(): void
    {
        parent::setUp();

        $this->app->instance(Clock::class, FixedClock::on('2026-12-01'));
        $this->app->forgetInstance(BusinessDate::class);
        Sanctum::actingAs(User::factory()->create());
        $this->engineering = DepartmentModel::factory()->create(['name' => 'Engineering']);
    }

    /**
     * @return array<string, array{0: string, 1: string, 2: bool, 3: int}>
     */
    public static function boundaries(): array
    {
        // joining date, status => is_highlighted, years_of_service on 2026-12-01 (ADR-002)
        return [
            'exactly five years' => ['2021-12-01', 'active', false, 5],
            'five years and one day' => ['2021-11-30', 'active', true, 5],
            'one day short of five years' => ['2021-12-02', 'active', false, 4],
            'inactive with ten years' => ['2016-01-01', 'inactive', false, 10],
            'joined today' => ['2026-12-01', 'active', false, 0],
        ];
    }

    #[Test]
    #[DataProvider('boundaries')]
    public function the_backend_computes_highlighting_and_years_of_service(string $joining, string $status, bool $highlighted, int $years): void
    {
        $employee = $this->employee(['joining_date' => $joining, 'status' => $status]);

        $this->getJson("/api/v1/employees/{$employee->id}")
            ->assertOk()
            ->assertJsonPath('data.is_highlighted', $highlighted)
            ->assertJsonPath('data.years_of_service', $years)
            ->assertJsonPath('meta.as_of', '2026-12-01');
    }

    #[Test]
    public function the_highlighted_filter_agrees_with_is_highlighted(): void
    {
        $long = $this->employee(['employee_code' => 'LONG-1', 'joining_date' => '2021-11-30']);
        $exact = $this->employee(['employee_code' => 'EXACT-1', 'joining_date' => '2021-12-01']);
        $inactive = $this->employee(['employee_code' => 'OLD-1', 'joining_date' => '2010-01-01', 'status' => 'inactive']);

        foreach (['true', '1'] as $value) {
            $this->assertSame([$long->id], $this->ids("highlighted={$value}"));
        }
        foreach (['false', '0'] as $value) {
            $this->assertEqualsCanonicalizing([$exact->id, $inactive->id], $this->ids("highlighted={$value}"));
        }
        $this->getJson('/api/v1/employees?highlighted=true')->assertJsonPath('data.0.is_highlighted', true);
    }

    #[Test]
    public function the_list_uses_the_collection_envelope_with_as_of_and_query_preserving_links(): void
    {
        foreach (range(1, 3) as $n) {
            $this->employee(['employee_code' => "ZYL-000{$n}", 'last_name' => "Rao{$n}"]);
        }

        $response = $this->getJson('/api/v1/employees?per_page=2&search=rao&sort=employee_code')->assertOk();

        $response->assertJsonPath('meta.as_of', '2026-12-01');
        $response->assertJsonPath('meta.pagination', ['current_page' => 1, 'per_page' => 2, 'total' => 3, 'last_page' => 2, 'from' => 1, 'to' => 2]);
        $this->assertStringContainsString('search=rao', (string) $response->json('links.next'));
        $this->assertSame(['ZYL-0001', 'ZYL-0002'], array_column($response->json('data'), 'employee_code'));
        $this->assertSame(
            ['id', 'employee_code', 'first_name', 'last_name', 'full_name', 'email', 'phone', 'designation', 'department', 'joining_date', 'status', 'years_of_service', 'is_highlighted', 'created_at', 'updated_at'],
            array_keys($response->json('data.0')),
        );
        $this->getJson('/api/v1/employees')->assertJsonPath('meta.pagination.per_page', 15);
    }

    #[Test]
    public function filters_combine_with_and(): void
    {
        $design = DepartmentModel::factory()->create(['name' => 'Design']);
        $match = $this->employee(['employee_code' => 'A-1', 'first_name' => 'Ananya', 'last_name' => 'Rao', 'department_id' => $design->id]);
        $this->employee(['employee_code' => 'A-2', 'first_name' => 'Ananya', 'last_name' => 'Rao', 'status' => 'inactive', 'department_id' => $design->id]);
        $this->employee(['employee_code' => 'A-3', 'first_name' => 'Ananya', 'last_name' => 'Rao']);

        $this->assertSame([$match->id], $this->ids("search=ananya%20rao&status=active&department_id={$design->id}"));
    }

    /**
     * @return array<string, array{0: string, 1: string}>
     */
    public static function invalidQueries(): array
    {
        return [
            'unknown sort' => ['sort=salary', 'sort'],
            'per_page too large' => ['per_page=500', 'per_page'],
            'unknown department' => ['department_id=999999', 'department_id'],
            'bad highlighted value' => ['highlighted=yes', 'highlighted'],
            'bad status' => ['status=retired', 'status'],
        ];
    }

    #[Test]
    #[DataProvider('invalidQueries')]
    public function invalid_queries_return_422(string $query, string $field): void
    {
        $this->getJson("/api/v1/employees?{$query}")->assertUnprocessable()->assertJsonValidationErrors([$field]);
    }

    #[Test]
    public function show_returns_404_employee_not_found_for_unknown_ids(): void
    {
        $this->getJson('/api/v1/employees/987654')->assertNotFound()->assertExactJson(['message' => 'Employee not found.', 'code' => 'EMPLOYEE_NOT_FOUND']);
        $this->getJson('/api/v1/employees/abc')->assertNotFound()->assertJsonPath('code', 'NOT_FOUND');
    }

    #[Test]
    public function store_creates_an_employee_with_derived_fields_and_a_location_header(): void
    {
        $response = $this->postJson('/api/v1/employees', $this->payload(['email' => '  Ananya.Rao@Example.com ']))->assertCreated();

        $id = $response->json('data.id');
        $response->assertHeader('Location', "/api/v1/employees/{$id}");
        $response->assertJsonPath('data.email', 'ananya.rao@example.com')
            ->assertJsonPath('data.full_name', 'Ananya Rao')
            ->assertJsonPath('data.department', ['id' => $this->engineering->id, 'name' => 'Engineering'])
            ->assertJsonPath('data.is_highlighted', true)
            ->assertJsonPath('data.years_of_service', 5)
            ->assertJsonPath('meta.as_of', '2026-12-01');
    }

    /**
     * @return array<string, array{0: array<string, mixed>, 1: string}>
     */
    public static function invalidBodies(): array
    {
        return [
            'code lower-case' => [['employee_code' => 'zyl-1'], 'employee_code'],
            'code too short' => [['employee_code' => 'AB'], 'employee_code'],
            'code taken' => [['employee_code' => 'TAKEN-1'], 'employee_code'],
            'first name missing' => [['first_name' => ''], 'first_name'],
            'last name too long' => [['last_name' => str_repeat('x', 101)], 'last_name'],
            'email invalid' => [['email' => 'not-an-email'], 'email'],
            'email taken (case-insensitive)' => [['email' => 'TAKEN@example.com'], 'email'],
            'phone invalid' => [['phone' => 'call me'], 'phone'],
            'designation missing' => [['designation' => null], 'designation'],
            'department unknown' => [['department_id' => 999999], 'department_id'],
            'joining date in the future' => [['joining_date' => '2026-12-02'], 'joining_date'],
            'joining date not a real date' => [['joining_date' => '2023-02-29'], 'joining_date'],
            'joining date wrong format' => [['joining_date' => '01/12/2021'], 'joining_date'],
            'joining date before 1950' => [['joining_date' => '1949-12-31'], 'joining_date'],
            'status invalid' => [['status' => 'retired'], 'status'],
        ];
    }

    /**
     * @param  array<string, mixed>  $override
     */
    #[Test]
    #[DataProvider('invalidBodies')]
    public function invalid_bodies_return_422_under_the_right_key(array $override, string $field): void
    {
        $this->employee(['employee_code' => 'TAKEN-1', 'email' => 'taken@example.com']);

        $this->postJson('/api/v1/employees', $this->payload($override))
            ->assertUnprocessable()
            ->assertJsonPath('code', 'VALIDATION_FAILED')
            ->assertJsonValidationErrors([$field]);
    }

    #[Test]
    public function the_future_date_rule_uses_the_asia_kolkata_business_date(): void
    {
        // 2026-12-01T20:00Z is already 2026-12-02 01:30 in Asia/Kolkata: the 2nd is "today", not future.
        $this->app->forgetInstance(Clock::class);
        $this->app->forgetInstance(BusinessDate::class);
        $this->app->register(DomainServiceProvider::class, force: true);
        $this->travelTo(Carbon::parse('2026-12-01 20:00:00', 'UTC'));

        $this->postJson('/api/v1/employees', $this->payload(['joining_date' => '2026-12-02']))->assertCreated()->assertJsonPath('meta.as_of', '2026-12-02');
        $this->postJson('/api/v1/employees', $this->payload(['employee_code' => 'NEXT-2', 'email' => 'b@example.com', 'joining_date' => '2026-12-03']))
            ->assertUnprocessable()->assertJsonValidationErrors(['joining_date']);
    }

    #[Test]
    public function update_replaces_the_employee_and_ignores_its_own_unique_values(): void
    {
        $employee = $this->employee(['employee_code' => 'ZYL-0001', 'email' => 'a@example.com']);
        $this->employee(['employee_code' => 'ZYL-0002', 'email' => 'b@example.com']);

        $this->putJson("/api/v1/employees/{$employee->id}", $this->payload(['employee_code' => 'ZYL-0001', 'email' => 'a@example.com', 'designation' => 'Lead', 'phone' => null]))
            ->assertOk()->assertJsonPath('data.designation', 'Lead')->assertJsonPath('data.phone', null);
        $this->putJson("/api/v1/employees/{$employee->id}", $this->payload(['employee_code' => 'ZYL-0002', 'email' => 'a@example.com']))
            ->assertUnprocessable()->assertJsonValidationErrors(['employee_code']);
        $this->putJson('/api/v1/employees/987654', $this->payload())->assertNotFound()->assertJsonPath('code', 'EMPLOYEE_NOT_FOUND');
    }

    #[Test]
    public function delete_is_a_hard_delete(): void
    {
        $employee = $this->employee();

        $this->deleteJson("/api/v1/employees/{$employee->id}")->assertNoContent();
        $this->assertDatabaseMissing('employees', ['id' => $employee->id]);
        $this->getJson("/api/v1/employees/{$employee->id}")->assertNotFound();
        $this->deleteJson("/api/v1/employees/{$employee->id}")->assertNotFound()->assertJsonPath('code', 'EMPLOYEE_NOT_FOUND');
    }

    /**
     * @param  array<string, mixed>  $attributes
     */
    private function employee(array $attributes = []): EmployeeModel
    {
        return EmployeeModel::factory()->forDepartment($this->engineering)->create($attributes + ['status' => 'active', 'joining_date' => '2020-01-01']);
    }

    /**
     * @param  array<string, mixed>  $override
     * @return array<string, mixed>
     */
    private function payload(array $override = []): array
    {
        return array_merge([
            'employee_code' => 'ZYL-0100',
            'first_name' => 'Ananya',
            'last_name' => 'Rao',
            'email' => 'ananya.rao@example.com',
            'phone' => '+91 98450 12345',
            'designation' => 'Senior Engineer',
            'department_id' => $this->engineering->id,
            'joining_date' => '2021-11-30',
            'status' => 'active',
        ], $override);
    }

    /**
     * @return list<int>
     */
    private function ids(string $query): array
    {
        return array_column($this->getJson("/api/v1/employees?per_page=100&{$query}")->assertOk()->json('data'), 'id');
    }
}
