<?php

declare(strict_types=1);

namespace App\Domain\Department\Enums;

/** Whitelisted department sort orders; values are the API `sort` parameter (API_SPECIFICATION §6.2). */
enum DepartmentSort: string
{
    case Name = 'name';
    case NameDesc = '-name';
    case CreatedAt = 'created_at';
    case CreatedAtDesc = '-created_at';
}
