<?php

declare(strict_types=1);

namespace App\Domain\Shared\Time;

/**
 * The source of "today": the current calendar date in the business timezone (ADR-002 §2).
 *
 * Only App\Application\Shared\BusinessDate may depend on this interface; every other
 * consumer receives the request-scoped BusinessDate so that one operation sees one date.
 */
interface Clock
{
    public function today(): CalendarDate;
}
