<?php

declare(strict_types=1);

namespace App\Application\Dashboard\UseCases;

use App\Application\Dashboard\DTOs\DashboardSummary;
use App\Application\Employee\DTOs\EmployeeListQuery;
use App\Application\Employee\UseCases\ListEmployees;
use App\Application\Shared\BusinessDate;
use App\Domain\Department\Repositories\DepartmentRepository;
use App\Domain\Department\ValueObjects\DepartmentCriteria;
use App\Domain\Employee\Enums\EmployeeSort;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Employee\Repositories\EmployeeRepository;
use App\Domain\Employee\Services\LongServiceHighlightPolicy;
use App\Domain\Employee\ValueObjects\EmployeeCriteria;
use App\Domain\Employee\ValueObjects\HighlightFilter;
use App\Domain\Shared\Pagination\PageRequest;

/**
 * Assembles the admin dashboard. The business date is read once; the long-service count uses the
 * policy cutoff for that date (the same filter as GET /employees?highlighted=true), and the recent
 * employees go through ListEmployees so their derived fields use the same date (ADR-002). A fixed
 * number of queries runs regardless of how much data exists: five counts and one short page.
 */
final class GetDashboardSummary
{
    private const RECENT_EMPLOYEES = 5;

    public function __construct(
        private readonly EmployeeRepository $employees,
        private readonly DepartmentRepository $departments,
        private readonly ListEmployees $listEmployees,
        private readonly BusinessDate $businessDate,
        private readonly LongServiceHighlightPolicy $policy,
    ) {}

    public function execute(): DashboardSummary
    {
        $asOf = $this->businessDate->today();

        $recent = $this->listEmployees->execute(
            new EmployeeListQuery(sort: EmployeeSort::JoiningDateDesc),
            new PageRequest(1, self::RECENT_EMPLOYEES),
        );

        return new DashboardSummary(
            totalEmployees: $this->employees->count(new EmployeeCriteria),
            activeEmployees: $this->employees->count(new EmployeeCriteria(status: EmploymentStatus::Active)),
            inactiveEmployees: $this->employees->count(new EmployeeCriteria(status: EmploymentStatus::Inactive)),
            longServiceEmployees: $this->employees->count(new EmployeeCriteria(
                highlight: new HighlightFilter(true, $this->policy->qualifyingJoinedBefore($asOf)),
            )),
            totalDepartments: $this->departments->count(new DepartmentCriteria),
            recentEmployees: $recent->page->items,
            asOf: $asOf,
        );
    }
}
