<?php

declare(strict_types=1);

namespace App\Application\Auth\Exceptions;

use RuntimeException;

/** Login failed. Deliberately generic: never says whether the email or the password was wrong. */
final class InvalidCredentials extends RuntimeException
{
    public function __construct()
    {
        parent::__construct('The provided credentials are incorrect.');
    }
}
