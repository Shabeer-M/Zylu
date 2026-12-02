<?php

declare(strict_types=1);

namespace App\Application\Dashboard\DTOs;

use App\Application\Employee\DTOs\LongServiceStatus;
use App\Domain\Shared\Time\CalendarDate;

/**
 * The admin dashboard figures. Every number is a count taken by the backend for one business date;
 * clients display them and never recompute eligibility.
 */
final readonly class DashboardSummary
{
    /**
     * @param  int  $longServiceEmployees  active employees with strictly more than five calendar years (is_highlighted)
     * @param  list<LongServiceStatus>  $recentEmployees  the most recently joined employees, newest first
     * @param  CalendarDate  $asOf  the one business date used for every figure
     */
    public function __construct(
        public int $totalEmployees,
        public int $activeEmployees,
        public int $inactiveEmployees,
        public int $longServiceEmployees,
        public int $totalDepartments,
        public array $recentEmployees,
        public CalendarDate $asOf,
    ) {}
}
