<?php

namespace Tests\Unit\Domain\Employee;

use App\Domain\Employee\Entities\Employee;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Employee\Exceptions\InvalidEmployee;
use App\Domain\Employee\ValueObjects\DepartmentRef;
use App\Domain\Shared\Time\CalendarDate;
use DateTimeImmutable;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;
use ValueError;

class EmployeeTest extends TestCase
{
    #[Test]
    public function it_holds_the_employee_attributes_and_derives_a_full_name(): void
    {
        $employee = self::employee();

        $this->assertSame(42, $employee->id());
        $this->assertSame('ZYL-0042', $employee->employeeCode());
        $this->assertSame('Ananya', $employee->firstName());
        $this->assertSame('Rao', $employee->lastName());
        $this->assertSame('Ananya Rao', $employee->fullName());
        $this->assertSame('ananya.rao@example.com', $employee->email());
        $this->assertNull($employee->phone());
        $this->assertSame('Senior Engineer', $employee->designation());
        $this->assertTrue($employee->department()->equals(new DepartmentRef(3, 'Engineering')));
        $this->assertSame('2021-11-30', $employee->joiningDate()->toString());
        $this->assertSame(EmploymentStatus::Active, $employee->status());
        $this->assertTrue($employee->isActive());
    }

    #[Test]
    public function an_unsaved_employee_has_no_id(): void
    {
        $this->assertNull(self::employee(id: null)->id());
    }

    /**
     * @return array<string, array{0: array<string, mixed>}>
     */
    public static function invalidAttributes(): array
    {
        return [
            'non-positive id' => [['id' => 0]],
            'blank employee code' => [['employeeCode' => '  ']],
            'blank first name' => [['firstName' => '']],
            'blank last name' => [['lastName' => ' ']],
            'blank designation' => [['designation' => '']],
            'email without @' => [['email' => 'ananya.example.com']],
            'blank phone (use null instead)' => [['phone' => '  ']],
        ];
    }

    /**
     * @param  array<string, mixed>  $override
     */
    #[Test]
    #[DataProvider('invalidAttributes')]
    public function it_enforces_its_invariants(array $override): void
    {
        $this->expectException(InvalidEmployee::class);

        self::employee(...$override);
    }

    #[Test]
    public function employment_status_maps_to_the_api_and_database_values(): void
    {
        $this->assertSame('active', EmploymentStatus::Active->value);
        $this->assertSame('inactive', EmploymentStatus::Inactive->value);
        $this->assertSame(EmploymentStatus::Inactive, EmploymentStatus::from('inactive'));
    }

    #[Test]
    public function an_unknown_employment_status_is_rejected(): void
    {
        $this->expectException(ValueError::class);

        EmploymentStatus::from('retired');
    }

    #[Test]
    public function a_department_reference_requires_a_positive_id_and_a_name(): void
    {
        $this->expectException(InvalidEmployee::class);

        new DepartmentRef(0, 'Engineering');
    }

    #[Test]
    public function a_department_reference_requires_a_non_blank_name(): void
    {
        $this->expectException(InvalidEmployee::class);

        new DepartmentRef(3, ' ');
    }

    public static function employee(
        ?int $id = 42,
        string $employeeCode = 'ZYL-0042',
        string $firstName = 'Ananya',
        string $lastName = 'Rao',
        string $email = 'ananya.rao@example.com',
        ?string $phone = null,
        string $designation = 'Senior Engineer',
        string $joiningDate = '2021-11-30',
        EmploymentStatus $status = EmploymentStatus::Active,
        ?DateTimeImmutable $createdAt = null,
        ?DateTimeImmutable $updatedAt = null,
    ): Employee {
        return new Employee(
            id: $id,
            employeeCode: $employeeCode,
            firstName: $firstName,
            lastName: $lastName,
            email: $email,
            phone: $phone,
            designation: $designation,
            department: new DepartmentRef(3, 'Engineering'),
            joiningDate: CalendarDate::fromString($joiningDate),
            status: $status,
            createdAt: $createdAt,
            updatedAt: $updatedAt,
        );
    }
}
