<?php

declare(strict_types=1);

namespace App\Domain\Employee\ValueObjects;

use App\Domain\Employee\Enums\EmployeeSort;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Employee\Exceptions\InvalidEmployee;
use App\Domain\Shared\Search\SearchTerm;

/**
 * Employee list filters (API_SPECIFICATION §5.2). All filters combine with AND.
 */
final class EmployeeCriteria
{
    public readonly ?SearchTerm $search;

    public function __construct(
        ?string $search = null,
        public readonly ?EmploymentStatus $status = null,
        public readonly ?int $departmentId = null,
        public readonly ?HighlightFilter $highlight = null,
        public readonly EmployeeSort $sort = EmployeeSort::Name,
    ) {
        if ($departmentId !== null && $departmentId < 1) {
            throw InvalidEmployee::nonPositiveId('department id', $departmentId);
        }

        $this->search = SearchTerm::fromNullable($search);
    }
}
