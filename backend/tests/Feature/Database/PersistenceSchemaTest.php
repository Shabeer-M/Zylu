<?php

namespace Tests\Feature\Database;

use Illuminate\Database\QueryException;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * docs/DATABASE_DESIGN.md §2-§4 and ADR-004, verified against MySQL (zylu_ems_testing).
 * Constraints are exercised with raw inserts so the DATABASE enforces them, not the application.
 */
class PersistenceSchemaTest extends TestCase
{
    use RefreshDatabase;

    /**
     * @return array<string, array{0: string, 1: string, 2: bool, 3: ?string}>
     */
    public static function employeeColumns(): array
    {
        return [
            'id' => ['id', 'bigint unsigned', false, null],
            'employee_code' => ['employee_code', 'varchar(20)', false, null],
            'first_name' => ['first_name', 'varchar(100)', false, null],
            'last_name' => ['last_name', 'varchar(100)', false, null],
            'email' => ['email', 'varchar(255)', false, null],
            'phone' => ['phone', 'varchar(20)', true, null],
            'designation' => ['designation', 'varchar(100)', false, null],
            'department_id' => ['department_id', 'bigint unsigned', false, null],
            'joining_date is date-only' => ['joining_date', 'date', false, null],
            'status enum with default' => ['status', "enum('active','inactive')", false, 'active'],
            'created_at' => ['created_at', 'timestamp', true, null],
            'updated_at' => ['updated_at', 'timestamp', true, null],
        ];
    }

    #[Test]
    #[DataProvider('employeeColumns')]
    public function the_employees_table_has_the_designed_columns(string $name, string $type, bool $nullable, ?string $default): void
    {
        $column = $this->column('employees', $name);

        $this->assertSame($type, $column['type']);
        $this->assertSame($nullable, $column['nullable']);
        $this->assertSame($default, $column['default']);
    }

    #[Test]
    public function the_departments_table_has_the_designed_columns(): void
    {
        $this->assertSame(['id', 'name', 'description', 'created_at', 'updated_at'], Schema::getColumnListing('departments'));
        $this->assertSame('varchar(100)', $this->column('departments', 'name')['type']);
        $this->assertFalse($this->column('departments', 'name')['nullable']);
        $this->assertSame('text', $this->column('departments', 'description')['type']);
        $this->assertTrue($this->column('departments', 'description')['nullable']);
    }

    #[Test]
    public function no_derived_values_are_stored(): void
    {
        foreach (['years_of_service', 'is_highlighted', 'highlighted', 'experience', 'full_name'] as $derived) {
            $this->assertFalse(Schema::hasColumn('employees', $derived), "{$derived} must be derived, never stored (BR-7).");
        }
    }

    /**
     * @return array<string, array{0: string, 1: string, 2: list<string>, 3: bool}>
     */
    public static function indexes(): array
    {
        return [
            'employee code unique' => ['employees', 'employees_employee_code_unique', ['employee_code'], true],
            'email unique' => ['employees', 'employees_email_unique', ['email'], true],
            'highlight/status filter' => ['employees', 'employees_status_joining_date_index', ['status', 'joining_date'], false],
            'joining date sort' => ['employees', 'employees_joining_date_index', ['joining_date'], false],
            'name sort' => ['employees', 'employees_last_name_first_name_index', ['last_name', 'first_name'], false],
            'department name unique' => ['departments', 'departments_name_unique', ['name'], true],
        ];
    }

    /**
     * @param  list<string>  $columns
     */
    #[Test]
    #[DataProvider('indexes')]
    public function the_designed_indexes_exist(string $table, string $name, array $columns, bool $unique): void
    {
        $index = collect(Schema::getIndexes($table))->firstWhere('name', $name);

        $this->assertNotNull($index, "Missing index {$name}.");
        $this->assertSame($columns, $index['columns']);
        $this->assertSame($unique, $index['unique']);
    }

    #[Test]
    public function the_department_foreign_key_restricts_deletes_and_cascades_updates(): void
    {
        $foreignKeys = Schema::getForeignKeys('employees');

        $this->assertCount(1, $foreignKeys);
        $this->assertSame(['department_id'], $foreignKeys[0]['columns']);
        $this->assertSame('departments', $foreignKeys[0]['foreign_table']);
        $this->assertSame(['id'], $foreignKeys[0]['foreign_columns']);
        $this->assertSame('restrict', strtolower($foreignKeys[0]['on_delete']));
        $this->assertSame('cascade', strtolower($foreignKeys[0]['on_update']));
    }

    #[Test]
    public function employee_codes_are_unique_case_insensitively(): void
    {
        $department = $this->insertDepartment('Engineering');
        $this->insertEmployee($department, ['employee_code' => 'ZYL-0001', 'email' => 'a@example.com']);

        $this->expectException(UniqueConstraintViolationException::class);

        $this->insertEmployee($department, ['employee_code' => 'zyl-0001', 'email' => 'b@example.com']);
    }

    #[Test]
    public function emails_are_unique_case_insensitively(): void
    {
        $department = $this->insertDepartment('Engineering');
        $this->insertEmployee($department, ['employee_code' => 'ZYL-0001', 'email' => 'ananya@example.com']);

        $this->expectException(UniqueConstraintViolationException::class);

        $this->insertEmployee($department, ['employee_code' => 'ZYL-0002', 'email' => 'Ananya@Example.com']);
    }

    #[Test]
    public function department_names_are_unique_case_insensitively(): void
    {
        $this->insertDepartment('Engineering');

        $this->expectException(UniqueConstraintViolationException::class);

        $this->insertDepartment('ENGINEERING');
    }

    #[Test]
    public function an_employee_cannot_reference_a_missing_department(): void
    {
        $exception = $this->captureQueryException(fn () => $this->insertEmployee(999_999));

        $this->assertSame(1452, $exception->errorInfo[1] ?? null, 'MySQL 1452: foreign key constraint fails on insert.');
    }

    #[Test]
    public function a_department_with_employees_cannot_be_deleted_by_the_database(): void
    {
        $department = $this->insertDepartment('Engineering');
        $this->insertEmployee($department);

        $exception = $this->captureQueryException(fn () => DB::table('departments')->where('id', $department)->delete());

        $this->assertSame(1451, $exception->errorInfo[1] ?? null, 'MySQL 1451: cannot delete a referenced parent row.');
        $this->assertSame(1, DB::table('departments')->where('id', $department)->count());
    }

    #[Test]
    public function an_empty_department_can_be_deleted(): void
    {
        $department = $this->insertDepartment('Design');

        $this->assertSame(1, DB::table('departments')->where('id', $department)->delete());
    }

    #[Test]
    public function the_status_column_rejects_unknown_values(): void
    {
        $department = $this->insertDepartment('Engineering');

        $this->captureQueryException(fn () => $this->insertEmployee($department, ['status' => 'retired']));
        $this->assertSame(0, DB::table('employees')->count());
    }

    #[Test]
    public function the_joining_date_is_required(): void
    {
        $department = $this->insertDepartment('Engineering');

        $this->captureQueryException(fn () => $this->insertEmployee($department, ['joining_date' => null]));
        $this->assertSame(0, DB::table('employees')->count());
    }

    #[Test]
    public function the_joining_date_round_trips_as_a_plain_date_including_leap_days(): void
    {
        $department = $this->insertDepartment('Engineering');

        foreach (['2020-02-29', '2024-02-29', '1999-12-31', '2026-01-01'] as $index => $date) {
            $this->insertEmployee($department, ['employee_code' => "D-{$index}", 'email' => "d{$index}@example.com", 'joining_date' => $date]);
            $this->assertSame($date, DB::table('employees')->where('employee_code', "D-{$index}")->value('joining_date'));
        }
    }

    #[Test]
    public function an_invalid_calendar_date_is_rejected_by_mysql(): void
    {
        $department = $this->insertDepartment('Engineering');

        $this->captureQueryException(fn () => $this->insertEmployee($department, ['joining_date' => '2023-02-29']));
        $this->assertSame(0, DB::table('employees')->count());
    }

    /**
     * @return array{type: string, nullable: bool, default: ?string}
     */
    private function column(string $table, string $name): array
    {
        $column = collect(Schema::getColumns($table))->firstWhere('name', $name);
        $this->assertNotNull($column, "Missing column {$table}.{$name}.");

        return [
            'type' => (string) $column['type'],
            'nullable' => (bool) $column['nullable'],
            'default' => $column['default'] === null ? null : (string) $column['default'],
        ];
    }

    private function insertDepartment(string $name): int
    {
        return (int) DB::table('departments')->insertGetId(['name' => $name, 'created_at' => now(), 'updated_at' => now()]);
    }

    /**
     * @param  array<string, mixed>  $overrides
     */
    private function insertEmployee(int $departmentId, array $overrides = []): void
    {
        DB::table('employees')->insert(array_merge([
            'employee_code' => 'ZYL-0001',
            'first_name' => 'Ananya',
            'last_name' => 'Rao',
            'email' => 'ananya@example.com',
            'phone' => null,
            'designation' => 'Engineer',
            'department_id' => $departmentId,
            'joining_date' => '2021-11-30',
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ], $overrides));
    }

    private function captureQueryException(callable $operation): QueryException
    {
        try {
            $operation();
        } catch (QueryException $exception) {
            return $exception;
        }

        $this->fail('The database accepted an operation its constraints should reject.');
    }
}
