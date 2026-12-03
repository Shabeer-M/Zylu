<?php

declare(strict_types=1);

namespace App\Domain\Department\Repositories;

use App\Domain\Department\Entities\Department;
use App\Domain\Department\Exceptions\DepartmentHasEmployees;
use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Department\Exceptions\DuplicateDepartment;
use App\Domain\Department\ValueObjects\DepartmentCriteria;
use App\Domain\Department\ValueObjects\DepartmentSummary;
use App\Domain\Shared\Pagination\PageRequest;
use App\Domain\Shared\Pagination\PaginatedResult;

interface DepartmentRepository
{
    public function findById(int $id): ?Department;

    public function findSummaryById(int $id): ?DepartmentSummary;

    /**
     * Ordered by the criteria's sort with the id as a unique tie-breaker.
     *
     * @return PaginatedResult<DepartmentSummary>
     */
    public function paginate(DepartmentCriteria $criteria, PageRequest $page): PaginatedResult;

    /** The number of departments matching the criteria (one COUNT query). */
    public function count(DepartmentCriteria $criteria): int;

    /**
     * @throws DuplicateDepartment
     */
    public function create(Department $department): Department;

    /**
     * @throws DepartmentNotFound
     * @throws DuplicateDepartment
     */
    public function update(Department $department): Department;

    /**
     * @throws DepartmentNotFound
     * @throws DepartmentHasEmployees
     */
    public function delete(int $id): void;

    public function existsByName(string $name, ?int $exceptId = null): bool;
}
