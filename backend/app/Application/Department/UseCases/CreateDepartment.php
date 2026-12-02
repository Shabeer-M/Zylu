<?php

declare(strict_types=1);

namespace App\Application\Department\UseCases;

use App\Application\Department\DTOs\DepartmentInput;
use App\Domain\Department\Entities\Department;
use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Department\Exceptions\DuplicateDepartment;
use App\Domain\Department\Repositories\DepartmentRepository;
use App\Domain\Department\ValueObjects\DepartmentSummary;

final class CreateDepartment
{
    public function __construct(private readonly DepartmentRepository $departments) {}

    /**
     * @throws DuplicateDepartment when the name is taken (validation normally catches this first)
     */
    public function execute(DepartmentInput $input): DepartmentSummary
    {
        if ($this->departments->existsByName($input->name)) {
            throw new DuplicateDepartment($input->name);
        }

        $created = $this->departments->create(new Department(null, $input->name, $input->description));

        return $this->departments->findSummaryById((int) $created->id()) ?? throw new DepartmentNotFound((int) $created->id());
    }
}
