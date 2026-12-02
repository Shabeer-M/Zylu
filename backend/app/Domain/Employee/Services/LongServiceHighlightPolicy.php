<?php

declare(strict_types=1);

namespace App\Domain\Employee\Services;

use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Shared\Time\CalendarDate;

/**
 * The single source of truth for long-service highlighting (BR-1..BR-4, ADR-002 §4).
 *
 * An employee is highlighted if and only if they are ACTIVE and the business date is strictly
 * after their fifth calendar anniversary. Anniversaries of a 29 February joining date fall on
 * 28 February in non-leap years. The policy is pure: "today" is always passed in, never read.
 */
final class LongServiceHighlightPolicy
{
    public const THRESHOLD_YEARS = 5;

    public function isHighlighted(EmploymentStatus $status, CalendarDate $joiningDate, CalendarDate $today): bool
    {
        if ($status !== EmploymentStatus::Active) {
            return false;
        }

        // Fewer than five completed years can never qualify. Checking this first also means the fifth
        // anniversary is only computed when it is on or before $today, so it is always representable
        // (e.g. a 9996 joining date never asks for year 10001).
        if ($this->completedYears($joiningDate, $today) < self::THRESHOLD_YEARS) {
            return false;
        }

        // Strictly after: exactly five years does not qualify, five years and one day does.
        return $today->isAfter($this->fifthAnniversary($joiningDate));
    }

    public function fifthAnniversary(CalendarDate $joiningDate): CalendarDate
    {
        return $joiningDate->addYearsClamped(self::THRESHOLD_YEARS);
    }

    /**
     * Whole calendar years completed on $today: the number of anniversaries (with the
     * 29 February clamp) on or before $today. Zero for a joining date that is today or later.
     */
    public function completedYears(CalendarDate $joiningDate, CalendarDate $today): int
    {
        if (! $joiningDate->isBefore($today)) {
            return 0;
        }

        $years = $today->year() - $joiningDate->year();

        return $joiningDate->addYearsClamped($years)->isAfter($today) ? $years - 1 : $years;
    }

    /**
     * The exclusive joining-date cutoff for database filtering (ADR-002 §4–§5):
     * for an ACTIVE employee, `joiningDate < qualifyingJoinedBefore($today)` holds exactly when
     * isHighlighted() is true. Uses rolling subtraction (29 Feb → 1 Mar), not the anniversary clamp.
     */
    public function qualifyingJoinedBefore(CalendarDate $today): CalendarDate
    {
        return $today->subYearsRolling(self::THRESHOLD_YEARS);
    }
}
