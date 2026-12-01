<?php

namespace Tests\Unit\Application\Shared;

use App\Application\Shared\BusinessDate;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;
use Tests\Support\Clock\SequenceClock;

/**
 * ADR-002 §3: one business date per scope, even if the clock moves (e.g. across midnight IST).
 */
class BusinessDateTest extends TestCase
{
    #[Test]
    public function it_reads_the_clock_once_and_keeps_returning_that_date(): void
    {
        $clock = new SequenceClock('2026-11-30', '2026-12-01', '2026-12-02');
        $businessDate = new BusinessDate($clock);

        $first = $businessDate->today();
        $second = $businessDate->today();
        $third = $businessDate->today();

        $this->assertSame('2026-11-30', $first->toString());
        $this->assertSame($first, $second, 'The same captured date object is returned.');
        $this->assertSame($first, $third);
        $this->assertSame(1, $clock->reads());
    }

    #[Test]
    public function the_clock_is_not_read_until_the_date_is_needed(): void
    {
        $clock = new SequenceClock('2026-11-30');

        $businessDate = new BusinessDate($clock);

        $this->assertSame(0, $clock->reads(), 'Constructing the scope must not read the clock.');

        $businessDate->today();

        $this->assertSame(1, $clock->reads());
    }

    #[Test]
    public function a_new_scope_reads_the_clock_again(): void
    {
        $clock = new SequenceClock('2026-11-30', '2026-12-01');

        $first = (new BusinessDate($clock))->today();
        $second = (new BusinessDate($clock))->today();

        $this->assertSame('2026-11-30', $first->toString());
        $this->assertSame('2026-12-01', $second->toString());
        $this->assertSame(2, $clock->reads());
    }
}
