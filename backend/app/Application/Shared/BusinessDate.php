<?php

declare(strict_types=1);

namespace App\Application\Shared;

use App\Domain\Shared\Time\CalendarDate;
use App\Domain\Shared\Time\Clock;

/**
 * The business date for one scope (one HTTP request, Octane request, queued job or CLI command).
 *
 * Reads the Clock at most once and returns that same date for the rest of the scope, so
 * validation, highlighting, filtering and `meta.as_of` can never disagree, even when the
 * scope crosses midnight in the business timezone (ADR-002 §3).
 *
 * Pure PHP; the per-scope lifetime comes from a scoped container binding in
 * Infrastructure\Providers\DomainServiceProvider. It is the only class allowed to depend on Clock.
 */
final class BusinessDate
{
    private ?CalendarDate $today = null;

    public function __construct(private readonly Clock $clock) {}

    public function today(): CalendarDate
    {
        return $this->today ??= $this->clock->today();
    }
}
