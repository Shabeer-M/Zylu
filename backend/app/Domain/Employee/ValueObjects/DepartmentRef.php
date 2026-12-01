<?php

declare(strict_types=1);

namespace App\Domain\Employee\ValueObjects;

use App\Domain\Employee\Exceptions\InvalidEmployee;

/**
 * The department an employee belongs to, by identity and display name (ARCHITECTURE §3.2).
 * The Employee aggregate references a department; it does not contain one.
 */
final class DepartmentRef
{
    public function __construct(
        public readonly int $id,
        public readonly string $name,
    ) {
        if ($id < 1) {
            throw InvalidEmployee::nonPositiveId('department id', $id);
        }

        if (trim($name) === '') {
            throw InvalidEmployee::blank('department name');
        }
    }

    public function equals(self $other): bool
    {
        return $this->id === $other->id && $this->name === $other->name;
    }
}
