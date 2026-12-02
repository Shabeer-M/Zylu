<?php

declare(strict_types=1);

namespace App\Application\Employee\UseCases;

use App\Application\Employee\DTOs\LongServiceStatus;
use App\Application\Shared\BusinessDate;
use App\Domain\Employee\Entities\Employee;
use App\Domain\Employee\Services\LongServiceHighlightPolicy;

/**
 * Applies the long-service highlighting rule to employees for the current business date.
 *
 * The business date is captured once at the start of the operation and used for every
 * employee, so one call (and, through the scoped BusinessDate, one request) never mixes dates.
 * The employee list/detail use cases in M6 build on this to produce API output.
 */
final class AssessLongServiceStatus
{
    public function __construct(
        private readonly BusinessDate $businessDate,
        private readonly LongServiceHighlightPolicy $policy,
    ) {}

    /**
     * @return list<LongServiceStatus> in the order given
     */
    public function execute(Employee ...$employees): array
    {
        $asOf = $this->businessDate->today();

        return array_values(array_map(
            fn (Employee $employee): LongServiceStatus => new LongServiceStatus(
                employee: $employee,
                yearsOfService: $this->policy->completedYears($employee->joiningDate(), $asOf),
                isHighlighted: $this->policy->isHighlighted($employee->status(), $employee->joiningDate(), $asOf),
                asOf: $asOf,
            ),
            $employees,
        ));
    }
}
