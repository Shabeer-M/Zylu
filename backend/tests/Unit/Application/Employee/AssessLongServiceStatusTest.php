<?php

namespace Tests\Unit\Application\Employee;

use App\Application\Employee\UseCases\AssessLongServiceStatus;
use App\Application\Shared\BusinessDate;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Employee\Services\LongServiceHighlightPolicy;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;
use Tests\Support\Clock\FixedClock;
use Tests\Support\Clock\SequenceClock;
use Tests\Unit\Domain\Employee\EmployeeTest;

class AssessLongServiceStatusTest extends TestCase
{
    #[Test]
    public function it_reports_years_of_service_highlight_and_the_business_date_used(): void
    {
        $useCase = self::useCase(FixedClock::on('2026-12-01'));

        [$status] = $useCase->execute(EmployeeTest::employee(joiningDate: '2021-11-30'));

        $this->assertSame('ZYL-0042', $status->employee->employeeCode());
        $this->assertSame(5, $status->yearsOfService);
        $this->assertTrue($status->isHighlighted, '5 years and 1 day qualifies even though completed years is 5.');
        $this->assertSame('2026-12-01', $status->asOf->toString());
    }

    #[Test]
    public function it_applies_the_rule_to_each_employee_with_their_own_status_and_joining_date(): void
    {
        $useCase = self::useCase(FixedClock::on('2026-12-01'));

        $statuses = $useCase->execute(
            EmployeeTest::employee(employeeCode: 'A-1', joiningDate: '2020-12-01'),
            EmployeeTest::employee(employeeCode: 'A-2', joiningDate: '2021-12-01'),
            EmployeeTest::employee(employeeCode: 'A-3', joiningDate: '2023-03-10'),
            EmployeeTest::employee(employeeCode: 'I-1', joiningDate: '2015-01-01', status: EmploymentStatus::Inactive),
        );

        $this->assertSame(
            ['A-1' => [6, true], 'A-2' => [5, false], 'A-3' => [3, false], 'I-1' => [11, false]],
            array_combine(
                array_map(fn ($s) => $s->employee->employeeCode(), $statuses),
                array_map(fn ($s) => [$s->yearsOfService, $s->isHighlighted], $statuses),
            ),
        );
    }

    #[Test]
    public function one_business_date_is_captured_for_the_whole_operation_even_if_the_clock_moves(): void
    {
        // Midnight passes between reads: a naive implementation reading the clock per employee
        // would evaluate the second employee on 2026-12-01 and highlight them.
        $clock = new SequenceClock('2026-11-30', '2026-12-01');
        $useCase = self::useCase($clock);

        $statuses = $useCase->execute(
            EmployeeTest::employee(employeeCode: 'A', joiningDate: '2020-01-01'),
            EmployeeTest::employee(employeeCode: 'B', joiningDate: '2021-11-30'),
        );

        $this->assertSame(['2026-11-30', '2026-11-30'], array_map(fn ($s) => $s->asOf->toString(), $statuses));
        $this->assertFalse($statuses[1]->isHighlighted, 'Exactly five years on the captured date 2026-11-30.');
        $this->assertSame(1, $clock->reads());
    }

    #[Test]
    public function an_empty_request_returns_no_statuses(): void
    {
        $this->assertSame([], self::useCase(FixedClock::on('2026-12-01'))->execute());
    }

    private static function useCase(FixedClock|SequenceClock $clock): AssessLongServiceStatus
    {
        return new AssessLongServiceStatus(new BusinessDate($clock), new LongServiceHighlightPolicy);
    }
}
