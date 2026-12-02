<?php

declare(strict_types=1);

namespace App\Infrastructure\Persistence\Mappers;

use App\Domain\Employee\Entities\Employee;
use App\Domain\Employee\ValueObjects\DepartmentRef;
use App\Domain\Shared\Time\CalendarDate;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use LogicException;

final class EmployeeMapper
{
    /** Requires the `department` relation (id, name) to be loaded. */
    public function toEntity(EmployeeModel $model): Employee
    {
        $department = $model->department ?? throw new LogicException('Employees must be loaded with their department.');

        return new Employee(
            id: $model->id,
            employeeCode: $model->employee_code,
            firstName: $model->first_name,
            lastName: $model->last_name,
            email: $model->email,
            phone: $model->phone,
            designation: $model->designation,
            department: new DepartmentRef($department->id, $department->name),
            // The DATE column is read as its raw "Y-m-d" string: no timezone conversion (BR-6).
            joiningDate: CalendarDate::fromString((string) $model->getRawOriginal('joining_date')),
            status: $model->status,
            createdAt: Timestamps::toUtc($model->created_at),
            updatedAt: Timestamps::toUtc($model->updated_at),
        );
    }

    /**
     * Persistable attributes. Derived values (years of service, highlight) do not exist here (BR-7).
     *
     * @return array<string, string|int|null>
     */
    public function toAttributes(Employee $employee): array
    {
        return [
            'employee_code' => $employee->employeeCode(),
            'first_name' => $employee->firstName(),
            'last_name' => $employee->lastName(),
            'email' => $employee->email(),
            'phone' => $employee->phone(),
            'designation' => $employee->designation(),
            'department_id' => $employee->department()->id,
            'joining_date' => $employee->joiningDate()->toString(),
            'status' => $employee->status()->value,
        ];
    }
}
