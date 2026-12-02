<?php

declare(strict_types=1);

namespace App\Application\Employee\UseCases;

use App\Domain\Employee\Exceptions\EmployeeNotFound;
use App\Domain\Employee\Repositories\EmployeeRepository;

/** Hard delete (D4): the row is permanently removed. */
final class DeleteEmployee
{
    public function __construct(private readonly EmployeeRepository $employees) {}

    /**
     * @throws EmployeeNotFound
     */
    public function execute(int $id): void
    {
        $this->employees->delete($id);
    }
}
