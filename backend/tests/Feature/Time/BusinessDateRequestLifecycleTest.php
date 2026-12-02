<?php

namespace Tests\Feature\Time;

use App\Application\Employee\UseCases\AssessLongServiceStatus;
use App\Application\Shared\BusinessDate;
use App\Domain\Shared\Time\Clock;
use App\Http\Middleware\ResetBusinessDate;
use Illuminate\Contracts\Http\Kernel as HttpKernel;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use PHPUnit\Framework\Attributes\Test;
use RuntimeException;
use Tests\Support\Clock\SequenceClock;
use Tests\TestCase;
use Tests\Unit\Domain\Employee\EmployeeTest;

/**
 * ADR-002 §3: one business date per HTTP request, never leaking into the next request, on every
 * path - success, rendered and escaped exceptions, validation failures, reads made before the
 * request or during termination. The SequenceClock returns the next day on every read, so the
 * date a request sees and the number of clock reads reveal exactly when instances are created.
 * Routes under /api/v1/__lifecycle exist only inside this test; no database access.
 */
class BusinessDateRequestLifecycleTest extends TestCase
{
    private SequenceClock $clock;

    protected function setUp(): void
    {
        parent::setUp();

        $this->clock = new SequenceClock('2026-11-28', '2026-11-29', '2026-11-30', '2026-12-01', '2026-12-02');
        $this->app->instance(Clock::class, $this->clock);

        Route::middleware('api')->prefix('api/v1/__lifecycle')->group(function (): void {
            Route::get('date', fn (BusinessDate $date) => ['date' => $date->today()->toString()]);
            Route::get('no-date', fn () => ['ok' => true]);
            Route::post('json', fn (BusinessDate $date) => response()->json(
                ['date' => $date->today()->toString(), 'nested' => ['ok' => true]],
                201,
                ['X-Lifecycle-Probe' => 'kept'],
            ));
            Route::get('throws', function (BusinessDate $date) {
                $date->today();

                throw new RuntimeException('failure after capturing the business date');
            });
            Route::post('invalid', function (Request $request, BusinessDate $date) {
                $date->today();
                $request->validate(['name' => ['required']]);

                return ['unreachable' => true];
            });
            Route::get('assessments', function () {
                $useCase = app(AssessLongServiceStatus::class);
                $first = $useCase->execute(EmployeeTest::employee(employeeCode: 'A', joiningDate: '2021-11-28'));
                $second = $useCase->execute(
                    EmployeeTest::employee(employeeCode: 'B', joiningDate: '2021-11-27'),
                    EmployeeTest::employee(employeeCode: 'C', joiningDate: '2024-01-01'),
                );

                return [
                    'as_of' => array_map(fn ($status) => $status->asOf->toString(), [...$first, ...$second]),
                    'direct' => app(BusinessDate::class)->today()->toString(),
                    'highlighted' => array_map(fn ($status) => $status->isHighlighted, [...$first, ...$second]),
                ];
            });
        });
    }

    #[Test]
    public function the_reset_is_the_first_global_middleware(): void
    {
        $global = $this->app->make(HttpKernel::class)->getGlobalMiddleware();

        $this->assertSame(ResetBusinessDate::class, $global[0] ?? null, 'It must run before any other middleware can read the date.');
    }

    #[Test]
    public function an_api_json_response_passes_through_the_reset_unchanged(): void
    {
        $this->postJson('/api/v1/__lifecycle/json', [], ['Accept' => 'text/html'])
            ->assertCreated()
            ->assertHeader('Content-Type', 'application/json')
            ->assertHeader('X-Lifecycle-Probe', 'kept')
            ->assertExactJson(['date' => '2026-11-28', 'nested' => ['ok' => true]]);

        $this->postJson('/api/v1/__lifecycle/json')
            ->assertCreated()
            ->assertJsonPath('date', '2026-11-29');

        $this->assertSame(2, $this->clock->reads());
    }

    #[Test]
    public function sequential_requests_capture_different_dates(): void
    {
        $this->getJson('/api/v1/__lifecycle/date')->assertOk()->assertJsonPath('date', '2026-11-28');
        $this->getJson('/api/v1/__lifecycle/date')->assertOk()->assertJsonPath('date', '2026-11-29');

        $this->assertSame(2, $this->clock->reads());
    }

    #[Test]
    public function an_exception_escaping_exception_handling_cannot_contaminate_the_next_request(): void
    {
        $this->withoutExceptionHandling();

        try {
            $this->getJson('/api/v1/__lifecycle/throws');
            $this->fail('The exception was expected to escape the kernel.');
        } catch (RuntimeException $exception) {
            $this->assertSame('failure after capturing the business date', $exception->getMessage());
        }

        $this->getJson('/api/v1/__lifecycle/date')->assertOk()->assertJsonPath('date', '2026-11-29');
        $this->assertSame(2, $this->clock->reads());
    }

    #[Test]
    public function a_rendered_500_cannot_contaminate_the_next_request(): void
    {
        $this->getJson('/api/v1/__lifecycle/throws')->assertStatus(500)->assertJsonPath('code', 'SERVER_ERROR');
        $this->getJson('/api/v1/__lifecycle/date')->assertOk()->assertJsonPath('date', '2026-11-29');

        $this->assertSame(2, $this->clock->reads());
    }

    #[Test]
    public function a_rendered_422_cannot_contaminate_the_next_request(): void
    {
        $this->postJson('/api/v1/__lifecycle/invalid', [])->assertStatus(422)->assertJsonPath('code', 'VALIDATION_FAILED');
        $this->getJson('/api/v1/__lifecycle/date')->assertOk()->assertJsonPath('date', '2026-11-29');

        $this->assertSame(2, $this->clock->reads());
    }

    #[Test]
    public function separate_use_case_calls_within_one_request_share_one_date_and_one_clock_read(): void
    {
        $this->getJson('/api/v1/__lifecycle/assessments')->assertOk()->assertExactJson([
            'as_of' => ['2026-11-28', '2026-11-28', '2026-11-28'],
            'direct' => '2026-11-28',
            // A: exactly five years on 2026-11-28 -> no; B: five years and one day -> yes; C: under five years -> no.
            'highlighted' => [false, true, false],
        ]);

        $this->assertSame(1, $this->clock->reads(), 'Two use-case calls and a direct read share one clock read.');
    }

    #[Test]
    public function a_request_never_reuses_a_date_captured_by_an_earlier_request(): void
    {
        $dates = [];

        foreach (range(1, 4) as $ignored) {
            $dates[] = $this->getJson('/api/v1/__lifecycle/date')->assertOk()->json('date');
        }

        $this->assertSame(['2026-11-28', '2026-11-29', '2026-11-30', '2026-12-01'], $dates);
        $this->assertSame(4, $this->clock->reads());
    }

    #[Test]
    public function the_reset_itself_neither_creates_a_business_date_nor_reads_the_clock(): void
    {
        $this->getJson('/api/v1/__lifecycle/no-date')->assertOk();
        $this->getJson('/api/v1/__lifecycle/no-date')->assertOk();

        $this->assertSame(0, $this->clock->reads(), 'Lazy initialisation: no read unless the date is requested.');
        $this->assertFalse($this->app->resolved(BusinessDate::class));
    }

    #[Test]
    public function a_date_read_before_the_request_is_discarded_when_the_request_begins(): void
    {
        $preRequest = $this->app->make(BusinessDate::class)->today()->toString();

        $this->getJson('/api/v1/__lifecycle/date')->assertOk()->assertJsonPath('date', '2026-11-29');

        $this->assertSame('2026-11-28', $preRequest);
        $this->assertSame(2, $this->clock->reads());
    }

    #[Test]
    public function a_termination_callback_that_reads_the_date_cannot_contaminate_the_next_request(): void
    {
        // The first request never reads the date, so the termination callback (Kernel::terminate(),
        // after the response) is the one that creates the instance and reads the clock.
        $seenAtTermination = [];
        $this->app->terminating(function () use (&$seenAtTermination): void {
            $seenAtTermination[] = $this->app->make(BusinessDate::class)->today()->toString();
        });

        $this->getJson('/api/v1/__lifecycle/no-date')->assertOk();
        $this->assertSame(['2026-11-28'], $seenAtTermination);

        // The next request must discard that termination-time instance and capture its own date.
        $this->getJson('/api/v1/__lifecycle/date')->assertOk()->assertJsonPath('date', '2026-11-29');

        $this->assertSame(['2026-11-28', '2026-11-29'], $seenAtTermination, 'Termination sees its own request\'s date.');
        $this->assertSame(2, $this->clock->reads());
    }

    #[Test]
    public function termination_callbacks_see_the_date_of_the_request_they_belong_to(): void
    {
        $seenAtTermination = [];
        $this->app->terminating(function () use (&$seenAtTermination): void {
            $seenAtTermination[] = $this->app->make(BusinessDate::class)->today()->toString();
        });

        $this->getJson('/api/v1/__lifecycle/date')->assertOk()->assertJsonPath('date', '2026-11-28');
        $this->getJson('/api/v1/__lifecycle/date')->assertOk()->assertJsonPath('date', '2026-11-29');

        $this->assertSame(['2026-11-28', '2026-11-29'], $seenAtTermination);
        $this->assertSame(2, $this->clock->reads(), 'Termination reuses the request\'s captured date; no extra clock read.');
    }
}
