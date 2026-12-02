<?php

declare(strict_types=1);

namespace App\Domain\Employee\Enums;

/**
 * Whitelisted employee sort orders; values are the API `sort` parameter (API_SPECIFICATION §5.2).
 * `name` orders by last name, then first name. Repositories always add the id as a tie-breaker.
 */
enum EmployeeSort: string
{
    case Name = 'name';
    case NameDesc = '-name';
    case JoiningDate = 'joining_date';
    case JoiningDateDesc = '-joining_date';
    case EmployeeCode = 'employee_code';
    case EmployeeCodeDesc = '-employee_code';
    case CreatedAt = 'created_at';
    case CreatedAtDesc = '-created_at';
}
