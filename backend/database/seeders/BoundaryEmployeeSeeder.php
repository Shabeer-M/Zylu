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
 * Highlighting boundary cases computed from the business date (DATABASE_DESIGN §7), so the demo
 * stays correct whenever it is seeded, plus a fixed 29 February joiner. Idempotent (matched by code).
 * Calendar years use CalendarDate::addYearsClamped (the M2 anniversary rule); only the
 * one-day offsets use plain day arithmetic.
 */
class BoundaryEmployeeSeeder extends Seeder
{
    public function run(BusinessDate $businessDate): void
    {
        $departmentId = DepartmentModel::query()->where('name', 'Human Resources')->value('id')
            ?? throw new RuntimeException('Seed departments first (DepartmentSeeder).');

        $today = $businessDate->today();
        $exactlyFiveYears = $today->addYearsClamped(-5);

        $cases = [
            'BND-EXACT-5Y' => ['Exactly', 'FiveYears', $exactlyFiveYears->toString(), EmploymentStatus::Active],
            'BND-5Y-PLUS-1D' => ['FiveYears', 'PlusOneDay', $this->shiftDays($exactlyFiveYears, -1), EmploymentStatus::Active],
            'BND-5Y-MINUS-1D' => ['FiveYears', 'MinusOneDay', $this->shiftDays($exactlyFiveYears, 1), EmploymentStatus::Active],
            'BND-6Y' => ['Six', 'Years', $today->addYearsClamped(-6)->toString(), EmploymentStatus::Active],
            'BND-4Y' => ['Four', 'Years', $today->addYearsClamped(-4)->toString(), EmploymentStatus::Active],
            'BND-INACTIVE-8Y' => ['Inactive', 'EightYears', $today->addYearsClamped(-8)->toString(), EmploymentStatus::Inactive],
            'BND-INACTIVE-2Y' => ['Inactive', 'TwoYears', $today->addYearsClamped(-2)->toString(), EmploymentStatus::Inactive],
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
