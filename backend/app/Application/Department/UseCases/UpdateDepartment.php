<?php

declare(strict_types=1);

namespace App\Application\Department\UseCases;

use App\Application\Department\DTOs\DepartmentInput;
use App\Domain\Department\Entities\Department;
use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Department\Exceptions\DuplicateDepartment;
use App\Domain\Department\Repositories\DepartmentRepository;
use App\Domain\Department\ValueObjects\DepartmentSummary;

final class UpdateDepartment
{
    public function __construct(private readonly DepartmentRepository $departments) {}

    /**
     * @throws DepartmentNotFound
     * @throws DuplicateDepartment
     */
    public function execute(int $id, DepartmentInput $input): DepartmentSummary
    {
        if ($this->departments->findById($id) === null) {
            throw new DepartmentNotFound($id);
        }
        if ($this->departments->existsByName($input->name, exceptId: $id)) {
            throw new DuplicateDepartment($input->name);
        }

        $this->departments->update(new Department($id, $input->name, $input->description));

        return $this->departments->findSummaryById($id) ?? throw new DepartmentNotFound($id);
    }
}
