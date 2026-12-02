<?php

declare(strict_types=1);

namespace App\Domain\Department\ValueObjects;

use App\Domain\Department\Entities\Department;
use App\Domain\Department\Exceptions\InvalidDepartment;

/**
 * Read model: a department with its employee count, computed by SQL and never stored (M3 D3).
 */
final class DepartmentSummary
{
    public function __construct(
        public readonly Department $department,
        public readonly int $employeesCount,
    ) {
        if ($employeesCount < 0) {
            throw new InvalidDepartment('The employee count cannot be negative.');
        }
    }
}
