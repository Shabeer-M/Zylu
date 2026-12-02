<?php

declare(strict_types=1);

namespace App\Infrastructure\Auth;

use App\Application\Auth\Contracts\LoginAttemptLimiter;
use Illuminate\Cache\RateLimiter;
use Psr\Log\LoggerInterface;

/**
 * LoginAttemptLimiter on Laravel's cache-backed RateLimiter: hit() increments atomically and the
 * window is fixed from the first hit (the timer is only set when absent).
 */
final class CacheLoginAttemptLimiter implements LoginAttemptLimiter
{
    public function __construct(
        private readonly RateLimiter $limiter,
        private readonly LoggerInterface $logger,
    ) {}

    public function reserve(string $key, int $maxAttempts, int $decaySeconds): ?int
    {
        if ($this->limiter->hit($key, $decaySeconds) <= $maxAttempts) {
            return null;
        }

        // The key is "login:<sha256 of the normalised email>|<ip>": no plaintext email is logged.
        $this->logger->warning('Login throttled.', ['key' => $key]);

        return max(1, $this->limiter->availableIn($key));
    }

    public function clear(string $key): void
    {
        $this->limiter->clear($key);
    }
}
