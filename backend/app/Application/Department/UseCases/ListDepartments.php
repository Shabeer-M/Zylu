<?php

declare(strict_types=1);

namespace App\Application\Department\UseCases;

use App\Domain\Department\Repositories\DepartmentRepository;
use App\Domain\Department\ValueObjects\DepartmentCriteria;
use App\Domain\Department\ValueObjects\DepartmentSummary;
use App\Domain\Shared\Pagination\PageRequest;
use App\Domain\Shared\Pagination\PaginatedResult;

final class ListDepartments
{
    public function __construct(private readonly DepartmentRepository $departments) {}

    /**
     * @return PaginatedResult<DepartmentSummary>
     */
    public function execute(DepartmentCriteria $criteria, PageRequest $page): PaginatedResult
    {
        return $this->departments->paginate($criteria, $page);
    }
}
