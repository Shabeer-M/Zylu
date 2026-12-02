<?php

namespace Tests\Feature\Api\V1\Departments;

use App\Infrastructure\Persistence\Models\DepartmentModel;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use App\Infrastructure\Persistence\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/** API_SPECIFICATION §6 (M5). */
class DepartmentApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        Sanctum::actingAs(User::factory()->create());
    }

    #[Test]
    public function the_list_uses_the_paginated_envelope_with_sql_employee_counts(): void
    {
        $engineering = DepartmentModel::factory()->create(['name' => 'Engineering', 'description' => 'Builds things.']);
        DepartmentModel::factory()->create(['name' => 'Design']);
        EmployeeModel::factory()->count(2)->forDepartment($engineering)->create();

        $response = $this->getJson('/api/v1/departments?per_page=1&search=e')->assertOk();

        $response->assertJsonPath('meta.pagination', ['current_page' => 1, 'per_page' => 1, 'total' => 2, 'last_page' => 2, 'from' => 1, 'to' => 1]);
        $response->assertJsonPath('data.0.name', 'Design');
        $this->assertStringContainsString('search=e', (string) $response->json('links.next'));
        $this->assertStringContainsString('page=2', (string) $response->json('links.next'));
        $this->assertNull($response->json('links.prev'));

        $engineeringRow = $this->getJson('/api/v1/departments?sort=-name')->json('data.0');
        $this->assertSame('Engineering', $engineeringRow['name']);
        $this->assertSame(2, $engineeringRow['employees_count']);
        $this->assertMatchesRegularExpression('/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/', $engineeringRow['created_at']);
        $this->assertSame(['id', 'name', 'description', 'employees_count', 'created_at', 'updated_at'], array_keys($engineeringRow));
    }

    #[Test]
    public function the_default_page_size_is_fifty_and_a_page_past_the_end_is_empty(): void
    {
        DepartmentModel::factory()->create();

        $this->getJson('/api/v1/departments')->assertJsonPath('meta.pagination.per_page', 50);
        $this->getJson('/api/v1/departments?page=9')->assertOk()->assertJsonPath('data', [])->assertJsonPath('meta.pagination.from', null);
    }

    /**
     * @return array<string, array{0: string, 1: string}>
     */
    public static function invalidQueries(): array
    {
        return [
            'unknown sort' => ['sort=budget', 'sort'],
            'per_page too large' => ['per_page=500', 'per_page'],
            'per_page zero' => ['per_page=0', 'per_page'],
            'page zero' => ['page=0', 'page'],
            'search too long' => ['search='.str_repeat('a', 101), 'search'],
        ];
    }

    #[Test]
    #[DataProvider('invalidQueries')]
    public function invalid_list_queries_return_422(string $query, string $field): void
    {
        $this->getJson("/api/v1/departments?{$query}")->assertUnprocessable()->assertJsonValidationErrors([$field]);
    }

    #[Test]
    public function show_returns_the_department_or_department_not_found(): void
    {
        $department = DepartmentModel::factory()->create(['name' => 'Finance']);

        $this->getJson("/api/v1/departments/{$department->id}")->assertOk()->assertJsonPath('data.name', 'Finance')->assertJsonPath('data.employees_count', 0);
        $this->getJson('/api/v1/departments/987654')->assertNotFound()->assertExactJson(['message' => 'Department not found.', 'code' => 'DEPARTMENT_NOT_FOUND']);
        $this->getJson('/api/v1/departments/abc')->assertNotFound()->assertJsonPath('code', 'NOT_FOUND');
    }

    #[Test]
    public function store_creates_a_department_with_a_location_header(): void
    {
        $response = $this->postJson('/api/v1/departments', ['name' => '  Legal  ', 'description' => ''])->assertCreated();

        $id = $response->json('data.id');
        $response->assertHeader('Location', "/api/v1/departments/{$id}");
        $response->assertJsonPath('data.name', 'Legal')->assertJsonPath('data.description', null)->assertJsonPath('data.employees_count', 0);
    }

    /**
     * @return array<string, array{0: array<string, mixed>, 1: string}>
     */
    public static function invalidBodies(): array
    {
        return [
            'name missing' => [[], 'name'],
            'name too short' => [['name' => 'A'], 'name'],
            'name too long' => [['name' => str_repeat('a', 101)], 'name'],
            'name taken (case-insensitive)' => [['name' => 'ENGINEERING'], 'name'],
            'description too long' => [['name' => 'Legal', 'description' => str_repeat('d', 1001)], 'description'],
        ];
    }

    /**
     * @param  array<string, mixed>  $body
     */
    #[Test]
    #[DataProvider('invalidBodies')]
    public function invalid_bodies_return_422_under_the_right_key(array $body, string $field): void
    {
        DepartmentModel::factory()->create(['name' => 'Engineering']);

        $this->postJson('/api/v1/departments', $body)->assertUnprocessable()->assertJsonPath('code', 'VALIDATION_FAILED')->assertJsonValidationErrors([$field]);
    }

    #[Test]
    public function update_replaces_the_department_and_ignores_its_own_name_for_uniqueness(): void
    {
        $department = DepartmentModel::factory()->create(['name' => 'Engineering', 'description' => 'Old']);
        DepartmentModel::factory()->create(['name' => 'Design']);

        $this->putJson("/api/v1/departments/{$department->id}", ['name' => 'engineering'])
            ->assertOk()->assertJsonPath('data.name', 'engineering')->assertJsonPath('data.description', null);
        $this->putJson("/api/v1/departments/{$department->id}", ['name' => 'Design'])->assertUnprocessable()->assertJsonValidationErrors(['name']);
        $this->putJson('/api/v1/departments/987654', ['name' => 'Ghost'])->assertNotFound()->assertJsonPath('code', 'DEPARTMENT_NOT_FOUND');
    }

    #[Test]
    public function patch_is_not_part_of_the_contract(): void
    {
        $department = DepartmentModel::factory()->create();

        $this->patchJson("/api/v1/departments/{$department->id}", ['name' => 'Patched'])->assertStatus(405)->assertJsonPath('code', 'METHOD_NOT_ALLOWED');
    }

    #[Test]
    public function an_empty_department_is_deleted(): void
    {
        $department = DepartmentModel::factory()->create();

        $this->deleteJson("/api/v1/departments/{$department->id}")->assertNoContent();
        $this->assertDatabaseMissing('departments', ['id' => $department->id]);
        $this->deleteJson("/api/v1/departments/{$department->id}")->assertNotFound()->assertJsonPath('code', 'DEPARTMENT_NOT_FOUND');
    }

    #[Test]
    public function a_department_with_employees_is_not_deleted(): void
    {
        $department = DepartmentModel::factory()->create();
        EmployeeModel::factory()->forDepartment($department)->create();

        $this->deleteJson("/api/v1/departments/{$department->id}")
            ->assertConflict()
            ->assertExactJson(['message' => 'The department still has employees and cannot be deleted.', 'code' => 'DEPARTMENT_HAS_EMPLOYEES']);
        $this->assertDatabaseHas('departments', ['id' => $department->id]);
    }
}
