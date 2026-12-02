<?php

namespace Tests\Support\Clock;

use App\Domain\Shared\Time\CalendarDate;
use App\Domain\Shared\Time\Clock;

/**
 * Test clock that always returns the same business date and counts how often it is read.
 */
final class FixedClock implements Clock
{
    private int $reads = 0;

    public function __construct(private readonly CalendarDate $today) {}

    public static function on(string $date): self
    {
        return new self(CalendarDate::fromString($date));
    }

    public function today(): CalendarDate
    {
        $this->reads++;

        return $this->today;
    }

    public function reads(): int
    {
        return $this->reads;
    }
}
