<?php

declare(strict_types=1);

namespace App\Domain\Employee\ValueObjects;

use App\Domain\Shared\Time\CalendarDate;

/**
 * The `highlighted` list filter (ADR-002 §5). The cutoff MUST come from
 * LongServiceHighlightPolicy::qualifyingJoinedBefore() for the request's business date, so the
 * database filter and the per-employee rule cannot disagree. Repositories apply it as
 * `status = 'active' AND joining_date < cutoff` (or its negation) and never recompute the rule.
 */
final class HighlightFilter
{
    public function __construct(
        public readonly bool $highlighted,
        public readonly CalendarDate $qualifyingJoinedBefore,
    ) {}
}
