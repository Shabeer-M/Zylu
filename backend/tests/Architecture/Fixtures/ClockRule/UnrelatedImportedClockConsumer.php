<?php

/*
 * FIXTURE — imports a DIFFERENT class that happens to be named Clock. Must NOT be flagged:
 * imports take precedence over namespace resolution. Never autoloaded or executed.
 */

namespace Tests\Architecture\Fixtures\ClockRule;

use Vendor\Scheduling\Clock;

final class UnrelatedImportedClockConsumer
{
    public function __construct(private readonly Clock $clock) {}

    public static function make(): self
    {
        return new self(Clock::system());
    }
}
