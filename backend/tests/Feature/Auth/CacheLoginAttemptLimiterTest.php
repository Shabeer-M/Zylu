<?php

namespace Tests\Feature\Auth;

use App\Application\Auth\Contracts\LoginAttemptLimiter;
use App\Infrastructure\Auth\CacheLoginAttemptLimiter;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * The cache-backed limiter behind the failed-login limit (M4 decision C): a fixed window from the
 * first attempt, atomic counting, and a Retry-After that counts down. Uses the array cache store.
 */
class CacheLoginAttemptLimiterTest extends TestCase
{
    private const KEY = 'login:test-key|203.0.113.7';

    private LoginAttemptLimiter $limiter;

    protected function setUp(): void
    {
        parent::setUp();

        $this->freezeSecond();
        $this->limiter = $this->app->make(LoginAttemptLimiter::class);
    }

    #[Test]
    public function the_container_binds_the_cache_adapter(): void
    {
        $this->assertInstanceOf(CacheLoginAttemptLimiter::class, $this->limiter);
    }

    #[Test]
    public function five_attempts_are_allowed_and_the_sixth_reports_the_remaining_window(): void
    {
        for ($attempt = 1; $attempt <= 5; $attempt++) {
            $this->assertNull($this->limiter->reserve(self::KEY, 5, 60), "Attempt {$attempt} must be allowed.");
        }

        $this->assertSame(60, $this->limiter->reserve(self::KEY, 5, 60));
    }

    #[Test]
    public function retry_after_counts_down_and_blocked_attempts_do_not_extend_the_window(): void
    {
        $this->exhaust();

        $this->travel(20)->seconds();
        $this->assertSame(40, $this->limiter->reserve(self::KEY, 5, 60));

        $this->travel(39)->seconds();
        $this->assertSame(1, $this->limiter->reserve(self::KEY, 5, 60));
    }

    #[Test]
    public function the_window_expires_after_sixty_seconds(): void
    {
        $this->exhaust();

        $this->travel(60)->seconds();

        $this->assertNull($this->limiter->reserve(self::KEY, 5, 60), 'A fresh window starts.');
    }

    #[Test]
    public function clear_resets_the_counter(): void
    {
        $this->exhaust();

        $this->limiter->clear(self::KEY);

        $this->assertNull($this->limiter->reserve(self::KEY, 5, 60));
    }

    #[Test]
    public function keys_are_independent(): void
    {
        $this->exhaust();

        $this->assertNull($this->limiter->reserve('login:other-key|203.0.113.7', 5, 60));
    }

    private function exhaust(): void
    {
        for ($attempt = 1; $attempt <= 5; $attempt++) {
            $this->limiter->reserve(self::KEY, 5, 60);
        }
    }
}
