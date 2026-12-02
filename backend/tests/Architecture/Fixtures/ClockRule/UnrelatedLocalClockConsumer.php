<?php

/*
 * FIXTURE — uses an unqualified Clock in a DIFFERENT namespace, so it resolves to
 * Tests\Architecture\Fixtures\ClockRule\Local\Clock. Must NOT be flagged. Never executed.
 */

namespace Tests\Architecture\Fixtures\ClockRule\Local;

final class UnrelatedLocalClockConsumer
{
    public function __construct(private readonly Clock $clock) {}

    public function isClock(object $candidate): bool
    {
        return $candidate instanceof Clock;
    }
}
