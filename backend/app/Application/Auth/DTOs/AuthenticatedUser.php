<?php

declare(strict_types=1);

namespace App\Application\Auth\DTOs;

final readonly class AuthenticatedUser
{
    public function __construct(
        public int $id,
        public string $name,
        public string $email,
    ) {}
}
