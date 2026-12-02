<?php

namespace Tests\Unit\Http;

use App\Application\Shared\BusinessDate;
use App\Domain\Shared\Time\Clock;
use App\Http\Middleware\ResetBusinessDate;
use Illuminate\Container\Container;
use Illuminate\Http\Request;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;
use Symfony\Component\HttpFoundation\Response;
use Tests\Support\Clock\SequenceClock;

class ResetBusinessDateTest extends TestCase
{
    #[Test]
    public function it_discards_an_existing_business_date_and_continues_the_pipeline(): void
    {
        $container = new Container;
        $clock = new SequenceClock('2026-11-28', '2026-11-29');
        $container->instance(Clock::class, $clock);
        $container->scoped(BusinessDate::class);

        $before = $container->make(BusinessDate::class);
        $before->today();

        $response = new Response('ok');
        $calls = 0;
        $result = (new ResetBusinessDate($container))->handle(Request::create('/api/v1/x'), function () use (&$calls, $response) {
            $calls++;

            return $response;
        });

        $this->assertSame($response, $result);
        $this->assertSame(1, $calls);

        $after = $container->make(BusinessDate::class);
        $this->assertNotSame($before, $after);
        $this->assertSame('2026-11-29', $after->today()->toString());
    }

    #[Test]
    public function it_never_resolves_the_business_date_or_reads_the_clock(): void
    {
        $container = new Container;
        $clock = new SequenceClock('2026-11-28');
        $container->instance(Clock::class, $clock);
        $container->scoped(BusinessDate::class);

        (new ResetBusinessDate($container))->handle(Request::create('/'), fn () => new Response);

        $this->assertFalse($container->resolved(BusinessDate::class));
        $this->assertSame(0, $clock->reads());
    }
}
