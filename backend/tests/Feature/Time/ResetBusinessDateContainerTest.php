<?php

namespace Tests\Feature\Time;

use App\Application\Shared\BusinessDate;
use App\Domain\Shared\Time\CalendarDate;
use App\Http\Middleware\ResetBusinessDate;
use Illuminate\Contracts\Container\Container;
use Illuminate\Contracts\Http\Kernel as HttpKernel;
use Illuminate\Http\Request;
use PHPUnit\Framework\Attributes\Test;
use ReflectionClass;
use Tests\Support\Clock\FixedClock;
use Tests\TestCase;

/**
 * ResetBusinessDate must act on the container that is handling the current request, never on a
 * container captured earlier (ADR-002 §3). The kernel builds a new Pipeline per request and
 * resolves middleware through it, and Illuminate\Contracts\Container\Container is an alias of
 * the resolving application. No database access.
 */
class ResetBusinessDateContainerTest extends TestCase
{
    #[Test]
    public function each_request_resolves_a_new_middleware_bound_to_the_handling_application(): void
    {
        $resolved = [];
        $this->app->resolving(ResetBusinessDate::class, function (ResetBusinessDate $middleware) use (&$resolved): void {
            $resolved[] = $middleware;
        });

        $this->get('/up')->assertOk();
        $this->get('/up')->assertOk();

        // Per request the kernel resolves global middleware twice: in the pipeline (handle) and again in
        // Kernel::terminateMiddleware() to look for a terminate() method. Nothing is cached between requests.
        $this->assertCount(4, $resolved);
        $this->assertCount(4, array_unique(array_map(spl_object_id(...), $resolved)), 'Every resolution is a new instance.');

        foreach ($resolved as $middleware) {
            $this->assertSame($this->app, self::injectedContainer($middleware));
        }
    }

    #[Test]
    public function the_middleware_has_no_terminate_hook_so_termination_never_resets_the_date(): void
    {
        // A terminate() method would clear the date while termination callbacks still need their request's date
        // (behaviour proven by BusinessDateRequestLifecycleTest::termination_callbacks_see_the_date_of_the_request_they_belong_to).
        $this->assertFalse((new ReflectionClass(ResetBusinessDate::class))->hasMethod('terminate'));
    }

    /**
     * Octane-style lifecycle (approximation: laravel/octane is not installed). Octane handles each
     * request with a sandbox clone of the application and points the kernel at it. The reset must
     * clear the sandbox's BusinessDate and leave the base application's untouched.
     */
    #[Test]
    public function an_application_swapped_in_for_the_request_is_the_one_that_is_reset(): void
    {
        $base = $this->app;
        $sandbox = clone $base;
        $sandbox->instance('app', $sandbox);
        $sandbox->instance(Container::class, $sandbox);

        $base->instance(BusinessDate::class, new BusinessDate(new FixedClock(CalendarDate::of(2026, 1, 1))));
        $sandbox->instance(BusinessDate::class, new BusinessDate(new FixedClock(CalendarDate::of(2026, 1, 2))));

        $resolvedBy = [];
        $sandbox->resolving(ResetBusinessDate::class, function (ResetBusinessDate $middleware) use (&$resolvedBy): void {
            $resolvedBy[] = self::injectedContainer($middleware);
        });

        $kernel = $base->make(HttpKernel::class);
        $kernel->setApplication($sandbox);

        try {
            $kernel->handle(Request::create('/up'));
        } finally {
            $kernel->setApplication($base);
        }

        $this->assertSame([$sandbox], $resolvedBy, 'The middleware was resolved with the sandbox as its container.');
        $this->assertFalse(self::hasInstance($sandbox, BusinessDate::class), 'The sandbox date was reset.');
        $this->assertTrue(self::hasInstance($base, BusinessDate::class), 'The base application was not touched.');
    }

    private static function injectedContainer(ResetBusinessDate $middleware): Container
    {
        return (fn (): Container => $this->container)->call($middleware);
    }

    private static function hasInstance(object $container, string $abstract): bool
    {
        return (fn (): bool => isset($this->instances[$abstract]))->call($container);
    }
}
