<?php

declare(strict_types=1);

namespace App\Application\Auth\DTOs;

use DateTimeImmutable;

final readonly class IssuedToken
{
    /**
     * @param  DateTimeImmutable  $expiresAt  the stored expiry instant, in UTC
     */
    public function __construct(
        #[\SensitiveParameter] public string $plainTextToken,
        public DateTimeImmutable $expiresAt,
    ) {}
}
