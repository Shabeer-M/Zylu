<?php

declare(strict_types=1);

namespace App\Domain\Employee\Exceptions;

use RuntimeException;

/**
 * The employee code or email is already taken. Validation normally catches this first; this is
 * the race-condition backstop raised from the database unique constraint (ARCHITECTURE §3.3).
 */
final class DuplicateEmployee extends RuntimeException
{
    public const FIELD_EMPLOYEE_CODE = 'employee_code';

    public const FIELD_EMAIL = 'email';

    public function __construct(public readonly string $field)
    {
        parent::__construct(sprintf('Another employee already has this %s.', str_replace('_', ' ', $field)));
    }
}
