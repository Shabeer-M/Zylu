<?php

declare(strict_types=1);

namespace App\Application\Auth\DTOs;

/**
 * The failed-login limiter key: normalised email (trimmed, lower-cased) + client IP. The email is
 * hashed, so the plaintext address never reaches the cache store.
 */
final readonly class LoginThrottleKey
{
    private function __construct(public string $value) {}

    public static function for(string $email, string $clientIp): self
    {
        $normalisedEmail = mb_strtolower(trim($email));

        return new self('login:'.hash('sha256', $normalisedEmail).'|'.$clientIp);
    }
}
