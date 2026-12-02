<?php

declare(strict_types=1);

namespace App\Domain\Department\Exceptions;

use RuntimeException;

/** The department name is already taken (case-insensitive). Race backstop for validation. */
final class DuplicateDepartment extends RuntimeException
{
    public function __construct(public readonly string $name)
    {
        parent::__construct(sprintf('A department named "%s" already exists.', $name));
    }
}
