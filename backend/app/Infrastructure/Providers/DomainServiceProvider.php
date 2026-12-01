<?php

declare(strict_types=1);

namespace App\Infrastructure\Providers;

use App\Application\Shared\BusinessDate;
use App\Domain\Employee\Services\LongServiceHighlightPolicy;
use App\Domain\Shared\Time\Clock;
use App\Infrastructure\Time\SystemClock;
use Illuminate\Contracts\Events\Dispatcher;
use Illuminate\Contracts\Foundation\Application;
use Illuminate\Foundation\Http\Events\RequestHandled;
use Illuminate\Support\ServiceProvider;

/**
 * Binds Domain/Application abstractions to their implementations (ARCHITECTURE §3.5).
 * Repository bindings are added with persistence in M3.
 */
final class DomainServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->singleton(
            Clock::class,
            fn (Application $app): Clock => new SystemClock((string) $app->make('config')->get('app.business_timezone')),
        );

        // One BusinessDate per scope, so the business date is read once per request/job/command.
        // Laravel itself resets scoped instances only between queued jobs (and Octane between requests).
        $this->app->scoped(BusinessDate::class);

        $this->app->singleton(LongServiceHighlightPolicy::class);
    }

    public function boot(Dispatcher $events): void
    {
        // Guarantee a fresh business date for every HTTP request even in a long-lived process that
        // handles several requests with one container (feature tests, custom servers), instead of
        // relying on PHP-FPM's process-per-request model (ADR-002 §3).
        $events->listen(RequestHandled::class, function (): void {
            $this->app->forgetInstance(BusinessDate::class);
        });
    }
}
