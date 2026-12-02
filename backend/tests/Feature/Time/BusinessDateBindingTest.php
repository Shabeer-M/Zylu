<?php

namespace Tests\Feature\Time;

use App\Application\Employee\UseCases\AssessLongServiceStatus;
use App\Application\Shared\BusinessDate;
use App\Domain\Shared\Time\Clock;
use App\Infrastructure\Time\SystemClock;
use Carbon\Carbon;
use Illuminate\Support\Facades\Route;
use PHPUnit\Framework\Attributes\Test;
use Tests\Support\Clock\SequenceClock;
use Tests\TestCase;
use Tests\Unit\Domain\Employee\EmployeeTest;

/**
 * Container wiring from Infrastructure\Providers\DomainServiceProvider (ADR-002 §2–§3).
 * Routes under /api/v1/__test exist only inside this test; no database access.
 */
class BusinessDateBindingTest extends TestCase
{
    protected function tearDown(): void
    {
        Carbon::setTestNow();

        parent::tearDown();
    }

    #[Test]
    public function the_clock_is_the_system_clock_in_the_configured_business_timezone(): void
    {
        $clock = $this->app->make(Clock::class);

        $this->assertInstanceOf(SystemClock::class, $clock);
        $this->assertSame($clock, $this->app->make(Clock::class), 'Clock is a singleton.');

        Carbon::setTestNow(Carbon::parse('2026-11-30T20:00:00Z'));
        $this->assertSame('2026-12-01', $clock->today()->toString(), 'Asia/Kolkata from config(app.business_timezone).');
    }

    #[Test]
    public function the_business_date_is_scoped_shared_within_a_scope_and_fresh_after_it(): void
    {
        $first = $this->app->make(BusinessDate::class);

        $this->assertSame($first, $this->app->make(BusinessDate::class));

        $this->app->forgetScopedInstances();

        $this->assertNotSame($first, $this->app->make(BusinessDate::class));
    }

    #[Test]
    public function every_consumer_in_one_request_sees_the_same_date_and_the_next_request_a_fresh_one(): void
    {
        $clock = new SequenceClock('2026-11-30', '2026-12-01', '2026-12-02');
        $this->app->instance(Clock::class, $clock);

        Route::middleware('api')->get('api/v1/__test/business-date', function (BusinessDate $injected) {
            $again = app(BusinessDate::class);
            $useCase = app(AssessLongServiceStatus::class);

            return [
                'injected' => $injected->today()->toString(),
                'resolved_again' => $again->today()->toString(),
                'same_instance' => $injected === $again,
                'use_case_as_of' => $useCase->execute(EmployeeTest::employee())[0]->asOf->toString(),
            ];
        });

        $this->getJson('/api/v1/__test/business-date')
            ->assertOk()
            ->assertExactJson([
                'injected' => '2026-11-30',
                'resolved_again' => '2026-11-30',
                'same_instance' => true,
                'use_case_as_of' => '2026-11-30',
            ]);

        $this->assertSame(1, $clock->reads(), 'The clock is read once per request.');

        // ResetBusinessDate (first global middleware) discards the previous request's instance; without
        // it, a long-lived container (as here) would reuse the first request's date.
        $this->getJson('/api/v1/__test/business-date')
            ->assertOk()
            ->assertJsonPath('injected', '2026-12-01');

        $this->assertSame(2, $clock->reads());
    }
}
