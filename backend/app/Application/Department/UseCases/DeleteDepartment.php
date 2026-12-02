<?php

declare(strict_types=1);

namespace App\Application\Department\UseCases;

use App\Domain\Department\Exceptions\DepartmentHasEmployees;
use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Department\Repositories\DepartmentRepository;

final class DeleteDepartment
{
    public function __construct(private readonly DepartmentRepository $departments) {}

    /**
     * Refused while employees reference the department (the FK RESTRICT is the backstop).
     *
     * @throws DepartmentNotFound
     * @throws DepartmentHasEmployees
     */
    public function execute(int $id): void
    {
        $this->departments->delete($id);
    }
}
