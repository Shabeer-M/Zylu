<?php

namespace Database\Seeders;

use App\Application\Shared\BusinessDate;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Shared\Time\CalendarDate;
use App\Infrastructure\Persistence\Models\DepartmentModel;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use DateTimeImmutable;
use DateTimeZone;
use Illuminate\Database\Seeder;
use RuntimeException;

/**
 * Highlighting boundary cases (DATABASE_DESIGN §7), recomputed from the business date on every
 * run so the demo stays correct whenever it is seeded, plus a fixed 29 February joiner.
 * Idempotent: rows are matched by employee code and overwritten.
 *
 * Every relative fixture derives from the database cutoff `$today->subYearsRolling(5)`
 * (ADR-002 §4; the same value as LongServiceHighlightPolicy::qualifyingJoinedBefore()):
 * an active employee is highlighted exactly when joining_date < cutoff. So:
 * - BND-CUTOFF           joined ON the cutoff: the first date that is NOT highlighted;
 * - BND-CUTOFF-MINUS-1D  the day before: the last date that IS highlighted;
 * - BND-CUTOFF-PLUS-1D   the day after: not highlighted.
 * The cutoff is not always the exact fifth anniversary: on 29 February it is 1 March five years
 * earlier (rolling), so 28 February five years earlier is already highlighted.
 * Year offsets from the cutoff use CalendarDate::addYearsClamped; one-day offsets use plain day
 * arithmetic.
 */
class BoundaryEmployeeSeeder extends Seeder
{
    public function run(BusinessDate $businessDate): void
    {
        $departmentId = DepartmentModel::query()->where('name', 'Human Resources')->value('id')
            ?? throw new RuntimeException('Seed departments first (DepartmentSeeder).');

        $cutoff = $businessDate->today()->subYearsRolling(5);

        $cases = [
            'BND-CUTOFF' => ['Cutoff', 'NotHighlighted', $cutoff->toString(), EmploymentStatus::Active],
            'BND-CUTOFF-MINUS-1D' => ['CutoffMinusDay', 'Highlighted', $this->shiftDays($cutoff, -1), EmploymentStatus::Active],
            'BND-CUTOFF-PLUS-1D' => ['CutoffPlusDay', 'NotHighlighted', $this->shiftDays($cutoff, 1), EmploymentStatus::Active],
            'BND-CUTOFF-MINUS-1Y' => ['CutoffMinusYear', 'Highlighted', $cutoff->addYearsClamped(-1)->toString(), EmploymentStatus::Active],
            'BND-CUTOFF-PLUS-1Y' => ['CutoffPlusYear', 'NotHighlighted', $cutoff->addYearsClamped(1)->toString(), EmploymentStatus::Active],
            'BND-INACTIVE-OLD' => ['Inactive', 'LongService', $cutoff->addYearsClamped(-3)->toString(), EmploymentStatus::Inactive],
            'BND-INACTIVE-NEW' => ['Inactive', 'ShortService', $cutoff->addYearsClamped(3)->toString(), EmploymentStatus::Inactive],
            'BND-LEAP-DAY' => ['Leap', 'DayJoiner', '2020-02-29', EmploymentStatus::Active],
        ];

        foreach ($cases as $code => [$firstName, $lastName, $joiningDate, $status]) {
            EmployeeModel::query()->updateOrCreate(['employee_code' => $code], [
                'first_name' => $firstName,
                'last_name' => $lastName,
                'email' => strtolower($code).'@example.com',
                'phone' => null,
                'designation' => 'Boundary Case',
                'department_id' => $departmentId,
                'joining_date' => $joiningDate,
                'status' => $status,
            ]);
        }
    }

    private function shiftDays(CalendarDate $date, int $days): string
    {
        return (new DateTimeImmutable($date->toString(), new DateTimeZone('UTC')))
            ->modify(sprintf('%+d days', $days))
            ->format('Y-m-d');
    }
}
