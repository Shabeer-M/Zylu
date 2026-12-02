<?php

namespace App\Providers;

use App\Infrastructure\Database\DestructiveCommandGuard;
use DateTimeZone;
use Illuminate\Contracts\Console\Kernel as ConsoleKernel;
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
