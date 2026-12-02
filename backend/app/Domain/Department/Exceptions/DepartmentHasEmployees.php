<?php

declare(strict_types=1);

namespace App\Domain\Department\Exceptions;

use RuntimeException;

/** BR-11: a department that still has employees cannot be deleted. */
final class DepartmentHasEmployees extends RuntimeException
{
    public function __construct(public readonly int $departmentId)
    {
        parent::__construct(sprintf('Department %d still has employees and cannot be deleted.', $departmentId));
    }
}
