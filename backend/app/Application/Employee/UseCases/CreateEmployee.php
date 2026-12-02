<?php

declare(strict_types=1);

namespace App\Application\Employee\UseCases;

use App\Application\Employee\DTOs\EmployeeInput;
use App\Application\Employee\DTOs\LongServiceStatus;
use App\Domain\Department\Repositories\DepartmentRepository;
use App\Domain\Employee\Repositories\EmployeeRepository;

final class CreateEmployee
{
    use SavesEmployees;

    public function __construct(
        private readonly EmployeeRepository $employeeRepository,
        private readonly DepartmentRepository $departmentRepository,
        private readonly AssessLongServiceStatus $assess,
    ) {}

    public function execute(EmployeeInput $input): LongServiceStatus
    {
        return $this->assess->execute($this->employeeRepository->create($this->toEntity(null, $input)))[0];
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
