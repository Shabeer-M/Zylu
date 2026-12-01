<?php

declare(strict_types=1);

namespace App\Domain\Employee\Enums;

/**
 * Employment status (A5). Backing values match the API and the employees.status column.
 */
enum EmploymentStatus: string
{
    case Active = 'active';
    case Inactive = 'inactive';
}
