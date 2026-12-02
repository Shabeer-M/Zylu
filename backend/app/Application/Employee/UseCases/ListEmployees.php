<?php

declare(strict_types=1);

namespace App\Application\Employee\UseCases;

use App\Application\Employee\DTOs\EmployeeList;
use App\Application\Employee\DTOs\EmployeeListQuery;
use App\Application\Shared\BusinessDate;
use App\Domain\Employee\Repositories\EmployeeRepository;
use App\Domain\Employee\Services\LongServiceHighlightPolicy;
use App\Domain\Employee\ValueObjects\EmployeeCriteria;
use App\Domain\Employee\ValueObjects\HighlightFilter;
use App\Domain\Shared\Pagination\PageRequest;
use App\Domain\Shared\Pagination\PaginatedResult;

/**
 * Lists employees with derived long-service values (ARCHITECTURE §3.3). The business date is read
 * once; the `highlighted` filter uses the policy cutoff for that date and every row is assessed
 * for the same date, so the filter and `is_highlighted` always agree (ADR-002).
 */
final class ListEmployees
{
    public function __construct(
        private readonly EmployeeRepository $employees,
        private readonly BusinessDate $businessDate,
        private readonly LongServiceHighlightPolicy $policy,
        private readonly AssessLongServiceStatus $assess,
    ) {}

    public function execute(EmployeeListQuery $query, PageRequest $page): EmployeeList
    {
        $asOf = $this->businessDate->today();

        $criteria = new EmployeeCriteria(
            search: $query->search,
            status: $query->status,
            departmentId: $query->departmentId,
            highlight: $query->highlighted === null ? null : new HighlightFilter($query->highlighted, $this->policy->qualifyingJoinedBefore($asOf)),
            sort: $query->sort,
        );

        $result = $this->employees->paginate($criteria, $page);

        // AssessLongServiceStatus keeps the order and uses the same scoped business date ($asOf).
        return new EmployeeList(
            new PaginatedResult($this->assess->execute(...$result->items), $result->total, $result->page),
            $asOf,
        );
    }
}
