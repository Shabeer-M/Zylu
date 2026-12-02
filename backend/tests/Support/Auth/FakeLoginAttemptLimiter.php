<?php

namespace Tests\Support\Auth;

use App\Application\Auth\Contracts\LoginAttemptLimiter;

/** Counts attempts per key without time, for Application unit tests. */
final class FakeLoginAttemptLimiter implements LoginAttemptLimiter
{
    /** @var array<string, int> */
    public array $attempts = [];

    /** @var list<string> */
    public array $calls = [];

    public function reserve(string $key, int $maxAttempts, int $decaySeconds): ?int
    {
        $this->calls[] = "reserve:{$maxAttempts}:{$decaySeconds}";
        $this->attempts[$key] = ($this->attempts[$key] ?? 0) + 1;

        return $this->attempts[$key] > $maxAttempts ? 42 : null;
    }

    public function clear(string $key): void
    {
        $this->calls[] = 'clear';
        unset($this->attempts[$key]);
    }
}
