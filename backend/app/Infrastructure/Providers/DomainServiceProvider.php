<?php

declare(strict_types=1);

namespace App\Infrastructure\Providers;

use App\Application\Shared\BusinessDate;
use App\Domain\Employee\Services\LongServiceHighlightPolicy;
use App\Domain\Shared\Time\Clock;
use App\Infrastructure\Time\SystemClock;
use Illuminate\Contracts\Foundation\Application;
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
        // Reset points: App\Http\Middleware\ResetBusinessDate at the start of every HTTP request;
        // Laravel's queue worker before every job (it flushes all scoped instances).
        $this->app->scoped(BusinessDate::class);

        $this->app->singleton(LongServiceHighlightPolicy::class);
    }
}
