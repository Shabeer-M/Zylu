<?php

namespace App\Providers;

use App\Infrastructure\Database\DestructiveCommandGuard;
use DateTimeZone;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Contracts\Console\Kernel as ConsoleKernel;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use InvalidArgumentException;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        //
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        $this->assertValidBusinessTimezone();
        $this->assertValidTokenTtl();

        // API_SPECIFICATION §8: 120 requests per minute per authenticated user, else per IP.
        // (Login has its own failed-attempt limit in the Login use case.)
        RateLimiter::for('api', fn (Request $request): Limit => Limit::perMinute(120)->by(
            (string) ($request->user()?->getAuthIdentifier() ?? $request->ip()),
        ));

        if ($this->app->runningInConsole()) {
            DestructiveCommandGuard::register(
                $this->app->make('config'),
                $this->app->make('events'),
                $this->app->make(ConsoleKernel::class),
            );
        }
    }

    /**
     * Fail fast at boot if BUSINESS_TIMEZONE is not a valid IANA identifier,
     * rather than silently computing business dates in the wrong zone.
     */
    /** Upper bound for AUTH_TOKEN_TTL_MINUTES: 365 days. */
    private const MAX_TOKEN_TTL_MINUTES = 525_600;

    /**
     * AUTH_TOKEN_TTL_MINUTES must be a whole number of minutes from 1 to 365 days (M4 decision E).
     * An empty, zero, negative, fractional, non-numeric or oversized value stops the application
     * at boot instead of issuing tokens that are already expired or practically permanent.
     */
    private function assertValidTokenTtl(): void
    {
        $ttl = config('auth_tokens.ttl_minutes');
        $minutes = is_int($ttl) ? $ttl : (is_string($ttl) && preg_match('/^[0-9]+$/', $ttl) === 1 ? (int) $ttl : null);

        if ($minutes === null || $minutes < 1 || $minutes > self::MAX_TOKEN_TTL_MINUTES) {
            throw new InvalidArgumentException(sprintf(
                'Invalid AUTH_TOKEN_TTL_MINUTES [%s]; expected a whole number of minutes from 1 to %d.',
                is_scalar($ttl) ? var_export($ttl, true) : get_debug_type($ttl),
                self::MAX_TOKEN_TTL_MINUTES,
            ));
        }
    }

    private function assertValidBusinessTimezone(): void
    {
        $timezone = config('app.business_timezone');

        if (! is_string($timezone) || ! in_array($timezone, DateTimeZone::listIdentifiers(), true)) {
            throw new InvalidArgumentException(sprintf(
                'Invalid BUSINESS_TIMEZONE [%s]; expected an IANA timezone identifier such as "Asia/Kolkata".',
                is_scalar($timezone) ? (string) $timezone : get_debug_type($timezone),
            ));
        }
    }
}
