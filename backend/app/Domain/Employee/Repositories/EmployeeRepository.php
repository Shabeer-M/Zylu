<?php

declare(strict_types=1);

namespace App\Domain\Employee\Repositories;

use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Employee\Entities\Employee;
use App\Domain\Employee\Exceptions\DuplicateEmployee;
use App\Domain\Employee\Exceptions\EmployeeNotFound;
use App\Domain\Employee\ValueObjects\EmployeeCriteria;
use App\Domain\Shared\Pagination\PageRequest;
use App\Domain\Shared\Pagination\PaginatedResult;

interface EmployeeRepository
{
    public function findById(int $id): ?Employee;

    /**
     * Ordered by the criteria's sort with the id as a unique tie-breaker.
     *
     * @return PaginatedResult<Employee>
     */
    public function paginate(EmployeeCriteria $criteria, PageRequest $page): PaginatedResult;

    /** The number of employees matching the criteria (one COUNT query; the sort is irrelevant). */
    public function count(EmployeeCriteria $criteria): int;

    /**
     * @throws DuplicateEmployee
     * @throws DepartmentNotFound
     */
    public function create(Employee $employee): Employee;

    /**
     * @throws EmployeeNotFound
     * @throws DuplicateEmployee
     * @throws DepartmentNotFound
     */
    public function update(Employee $employee): Employee;

    /**
     * Permanently removes the employee (D4, hard delete).
     *
     * @throws EmployeeNotFound
     */
    public function delete(int $id): void;

    public function existsByEmployeeCode(string $employeeCode, ?int $exceptId = null): bool;

    public function existsByEmail(string $email, ?int $exceptId = null): bool;

    public function countByDepartment(int $departmentId): int;
}
