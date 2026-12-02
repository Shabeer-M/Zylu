<?php

declare(strict_types=1);

namespace App\Application\Auth\Exceptions;

use RuntimeException;

/** No authenticated user for the current request. */
final class Unauthenticated extends RuntimeException
{
    public function __construct()
    {
        parent::__construct('Unauthenticated.');
    }
}
