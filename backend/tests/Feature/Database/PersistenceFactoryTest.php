<?php

namespace Tests\Feature\Database;

use App\Domain\Employee\Enums\EmploymentStatus;
use App\Infrastructure\Persistence\Models\DepartmentModel;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

class PersistenceFactoryTest extends TestCase
{
    use RefreshDatabase;

    #[Test]
    public function the_department_factory_creates_valid_departments(): void
    {
        $departments = DepartmentModel::factory()->count(8)->create();

        $this->assertCount(8, $departments->pluck('name')->unique());

        foreach ($departments as $department) {
            $this->assertNotSame('', trim($department->name));
            $this->assertLessThanOrEqual(100, mb_strlen($department->name));
        }
    }

    #[Test]
    public function the_employee_factory_creates_valid_employees_with_a_department(): void
    {
        $employees = EmployeeModel::factory()->count(40)->create();

        $this->assertCount(40, $employees->pluck('employee_code')->unique());
        $this->assertCount(40, $employees->pluck('email')->unique());

        foreach ($employees as $employee) {
            $this->assertMatchesRegularExpression('/^[A-Z0-9-]{3,20}$/', $employee->employee_code);
            $this->assertSame(strtolower($employee->email), $employee->email);
            $this->assertMatchesRegularExpression('/^\d{4}-\d{2}-\d{2}$/', (string) $employee->getRawOriginal('joining_date'));
            $this->assertInstanceOf(EmploymentStatus::class, $employee->status);
            $this->assertNotNull($employee->department);
            $this->assertLessThanOrEqual(100, mb_strlen($employee->designation));
        }
    }

    #[Test]
    public function the_employee_factory_states_set_status_joining_date_and_department(): void
    {
        $department = DepartmentModel::factory()->create(['name' => 'Engineering']);

        $active = EmployeeModel::factory()->active()->joinedOn('2020-02-29')->forDepartment($department)->create();
        $inactive = EmployeeModel::factory()->inactive()->create();

        $this->assertSame(EmploymentStatus::Active, $active->status);
        $this->assertSame('2020-02-29', $active->getRawOriginal('joining_date'));
        $this->assertSame($department->id, $active->department_id);
        $this->assertSame(EmploymentStatus::Inactive, $inactive->status);
    }

    #[Test]
    public function a_department_lists_its_employees(): void
    {
        $department = DepartmentModel::factory()->create();
        EmployeeModel::factory()->count(3)->forDepartment($department)->create();
        EmployeeModel::factory()->count(2)->create();

        $this->assertCount(3, $department->employees);
        $this->assertSame(3, DepartmentModel::withCount('employees')->findOrFail($department->id)->employees_count);
    }
}
