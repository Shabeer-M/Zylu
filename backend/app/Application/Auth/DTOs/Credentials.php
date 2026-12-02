<?php

declare(strict_types=1);

namespace App\Application\Auth\DTOs;

final readonly class Credentials
{
    public function __construct(
        public string $email,
        #[\SensitiveParameter] public string $password,
        public string $clientIp,
    ) {}
}
