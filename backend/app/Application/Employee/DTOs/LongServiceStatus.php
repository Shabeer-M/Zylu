<?php

declare(strict_types=1);

namespace App\Application\Employee\DTOs;

use App\Domain\Employee\Entities\Employee;
use App\Domain\Shared\Time\CalendarDate;

/**
 * An employee together with the long-service facts derived for one business date.
 * These values feed `years_of_service`, `is_highlighted` and `meta.as_of` in the API (M6);
 * they are never stored (BR-7).
 */
final class LongServiceStatus
{
    public function __construct(
        public readonly Employee $employee,
        public readonly int $yearsOfService,
        public readonly bool $isHighlighted,
        public readonly CalendarDate $asOf,
    ) {}
}
