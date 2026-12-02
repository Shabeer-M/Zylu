<?php

declare(strict_types=1);

namespace App\Application\Auth\Exceptions;

use RuntimeException;

/** The failed-login limit for this email + IP is exhausted; credentials were not checked. */
final class TooManyLoginAttempts extends RuntimeException
{
    public function __construct(public readonly int $retryAfterSeconds)
    {
        parent::__construct('Too many login attempts.');
    }
}
