<?php

declare(strict_types=1);

namespace App\Domain\Employee\Exceptions;

use RuntimeException;

final class EmployeeNotFound extends RuntimeException
{
    public function __construct(public readonly int $employeeId)
    {
        parent::__construct(sprintf('Employee %d was not found.', $employeeId));
    }
}
