<?php

declare(strict_types=1);

namespace App\Application\Employee\UseCases;

use App\Application\Employee\DTOs\EmployeeInput;
use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Department\Repositories\DepartmentRepository;
use App\Domain\Employee\Entities\Employee;
use App\Domain\Employee\Exceptions\DuplicateEmployee;
use App\Domain\Employee\Repositories\EmployeeRepository;
use App\Domain\Employee\ValueObjects\DepartmentRef;

/**
 * Shared by CreateEmployee and UpdateEmployee: uniqueness checks (validation normally reports
 * these first; this and the DB constraint are the race backstops) and entity construction.
 */
trait SavesEmployees
{
    abstract protected function employees(): EmployeeRepository;

    abstract protected function departments(): DepartmentRepository;

    /**
     * @throws DuplicateEmployee
     * @throws DepartmentNotFound
     */
    private function toEntity(?int $id, EmployeeInput $input): Employee
    {
        if ($this->employees()->existsByEmployeeCode($input->employeeCode, $id)) {
            throw new DuplicateEmployee(DuplicateEmployee::FIELD_EMPLOYEE_CODE);
        }
        if ($this->employees()->existsByEmail($input->email, $id)) {
            throw new DuplicateEmployee(DuplicateEmployee::FIELD_EMAIL);
        }

        $department = $this->departments()->findById($input->departmentId) ?? throw new DepartmentNotFound($input->departmentId);

        return new Employee(
            id: $id,
            employeeCode: $input->employeeCode,
            firstName: $input->firstName,
            lastName: $input->lastName,
            email: $input->email,
            phone: $input->phone,
            designation: $input->designation,
            department: new DepartmentRef((int) $department->id(), $department->name()),
            joiningDate: $input->joiningDate,
            status: $input->status,
        );
    }
}
