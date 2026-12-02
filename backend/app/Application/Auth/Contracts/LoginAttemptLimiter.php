<?php

declare(strict_types=1);

namespace App\Application\Auth\Contracts;

/**
 * Port for counting login attempts per key in a fixed window (M4 decision C).
 */
interface LoginAttemptLimiter
{
    /**
     * Atomically records an attempt for the key. Returns the seconds until the window resets when
     * the attempt exceeds $maxAttempts, otherwise null. The window starts at the first attempt and
     * is not extended by later ones.
     */
    public function reserve(string $key, int $maxAttempts, int $decaySeconds): ?int;

    /** Forgets every attempt recorded for the key. */
    public function clear(string $key): void;
}
