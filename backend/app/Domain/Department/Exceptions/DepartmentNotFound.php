<?php

declare(strict_types=1);

namespace App\Domain\Department\Exceptions;

use RuntimeException;

final class DepartmentNotFound extends RuntimeException
{
    public function __construct(public readonly int $departmentId)
    {
        parent::__construct(sprintf('Department %d was not found.', $departmentId));
    }
}
