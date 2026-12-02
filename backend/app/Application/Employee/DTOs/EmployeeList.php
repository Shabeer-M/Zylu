<?php

declare(strict_types=1);

namespace App\Application\Employee\DTOs;

use App\Domain\Shared\Pagination\PaginatedResult;
use App\Domain\Shared\Time\CalendarDate;

final readonly class EmployeeList
{
    /**
     * @param  PaginatedResult<LongServiceStatus>  $page
     * @param  CalendarDate  $asOf  the one business date used for the filter and every derived value
     */
    public function __construct(
        public PaginatedResult $page,
        public CalendarDate $asOf,
    ) {}
}
