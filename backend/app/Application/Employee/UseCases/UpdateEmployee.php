<?php

declare(strict_types=1);

namespace App\Application\Employee\UseCases;

use App\Application\Employee\DTOs\EmployeeInput;
use App\Application\Employee\DTOs\LongServiceStatus;
use App\Domain\Department\Repositories\DepartmentRepository;
use App\Domain\Employee\Exceptions\EmployeeNotFound;
use App\Domain\Employee\Repositories\EmployeeRepository;

final class UpdateEmployee
{
    use SavesEmployees;

    public function __construct(
        private readonly EmployeeRepository $employeeRepository,
        private readonly DepartmentRepository $departmentRepository,
        private readonly AssessLongServiceStatus $assess,
    ) {}

    /**
     * @throws EmployeeNotFound
     */
    public function execute(int $id, EmployeeInput $input): LongServiceStatus
    {
        if ($this->employeeRepository->findById($id) === null) {
            throw new EmployeeNotFound($id);
        }

        return $this->assess->execute($this->employeeRepository->update($this->toEntity($id, $input)))[0];
    }

    protected function employees(): EmployeeRepository
    {
        return $this->employeeRepository;
    }

    protected function departments(): DepartmentRepository
    {
        return $this->departmentRepository;
    }
}
