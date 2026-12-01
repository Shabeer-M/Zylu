<?php

declare(strict_types=1);

namespace App\Domain\Employee\Exceptions;

use InvalidArgumentException;

/**
 * An employee or department reference violates a domain invariant. Input validation happens
 * earlier (Form Requests); this is defence in depth and carries no HTTP knowledge.
 */
final class InvalidEmployee extends InvalidArgumentException
{
    public static function blank(string $attribute): self
    {
        return new self(sprintf('The employee %s must not be blank.', $attribute));
    }

    public static function nonPositiveId(string $attribute, int $id): self
    {
        return new self(sprintf('The %s must be a positive integer, %d given.', $attribute, $id));
    }

    public static function invalidEmail(string $email): self
    {
        return new self(sprintf('"%s" is not a valid email address.', $email));
    }
}
