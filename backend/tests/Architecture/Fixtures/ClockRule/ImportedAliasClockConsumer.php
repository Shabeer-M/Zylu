<?php

/*
 * FIXTURE — imports the real Clock under an alias. Must be flagged (aliases are honoured).
 * Never autoloaded or executed; excluded from Pint and Larastan.
 */

namespace Tests\Architecture\Fixtures\ClockRule;

use App\Domain\Shared\Time\Clock as BusinessClock;

final class ImportedAliasClockConsumer
{
    public function __construct(private readonly BusinessClock $clock) {}
}
