<?php

declare(strict_types=1);

namespace App\Infrastructure\Providers;

use App\Application\Auth\Contracts\Authenticator;
use App\Application\Auth\Contracts\LoginAttemptLimiter;
use App\Application\Shared\BusinessDate;
use App\Domain\Department\Repositories\DepartmentRepository;
use App\Domain\Employee\Repositories\EmployeeRepository;
use App\Domain\Employee\Services\LongServiceHighlightPolicy;
use App\Domain\Shared\Time\Clock;
use App\Infrastructure\Auth\CacheLoginAttemptLimiter;
use App\Infrastructure\Auth\SanctumAuthenticator;
use App\Infrastructure\Persistence\Repositories\EloquentDepartmentRepository;
use App\Infrastructure\Persistence\Repositories\EloquentEmployeeRepository;
use App\Infrastructure\Time\SystemClock;
use Illuminate\Contracts\Foundation\Application;
use Illuminate\Support\ServiceProvider;

/**
 * Binds Domain/Application abstractions to their implementations (ARCHITECTURE §3.5).
 * Repositories are bound to their Eloquent adapters (M3).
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

        $this->app->scoped(EmployeeRepository::class, EloquentEmployeeRepository::class);

        // Not shared: the authenticator reads the current request (session, user, IP).
        $this->app->bind(Authenticator::class, SanctumAuthenticator::class);
        $this->app->bind(LoginAttemptLimiter::class, CacheLoginAttemptLimiter::class);
        $this->app->scoped(DepartmentRepository::class, EloquentDepartmentRepository::class);
    }
}
