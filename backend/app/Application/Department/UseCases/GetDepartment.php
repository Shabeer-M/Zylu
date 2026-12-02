<?php

declare(strict_types=1);

namespace App\Application\Department\UseCases;

use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Department\Repositories\DepartmentRepository;
use App\Domain\Department\ValueObjects\DepartmentSummary;

final class GetDepartment
{
    public function __construct(private readonly DepartmentRepository $departments) {}

    /**
     * @throws DepartmentNotFound
     */
    public function execute(int $id): DepartmentSummary
    {
        return $this->departments->findSummaryById($id) ?? throw new DepartmentNotFound($id);
    }
}
