<?php

namespace Tests\Support\Clock;

use App\Domain\Shared\Time\CalendarDate;
use App\Domain\Shared\Time\Clock;
use LogicException;

/**
 * Test clock that returns the next date on every read, simulating time passing (e.g. midnight)
 * between two reads. Used to prove that a business date is captured only once per operation.
 */
final class SequenceClock implements Clock
{
    /** @var list<CalendarDate> */
    private array $dates;

    private int $reads = 0;

    public function __construct(string ...$dates)
    {
        if ($dates === []) {
            throw new LogicException('SequenceClock needs at least one date.');
        }

        $this->dates = array_values(array_map(CalendarDate::fromString(...), $dates));
    }

    public function today(): CalendarDate
    {
        $date = $this->dates[min($this->reads, count($this->dates) - 1)];
        $this->reads++;

        return $date;
    }

    public function reads(): int
    {
        return $this->reads;
    }
}
