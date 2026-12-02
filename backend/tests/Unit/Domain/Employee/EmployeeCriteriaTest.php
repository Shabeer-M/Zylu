<?php

namespace Tests\Unit\Domain\Employee;

use App\Domain\Employee\Enums\EmployeeSort;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Employee\Exceptions\InvalidEmployee;
use App\Domain\Employee\ValueObjects\EmployeeCriteria;
use App\Domain\Employee\ValueObjects\HighlightFilter;
use App\Domain\Shared\Time\CalendarDate;
use App\Domain\Shared\Time\InvalidTimestamp;
use DateTimeImmutable;
use DateTimeZone;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;
use ValueError;

class EmployeeCriteriaTest extends TestCase
{
    #[Test]
    public function it_defaults_to_no_filters_and_name_order(): void
    {
        $criteria = new EmployeeCriteria;

        $this->assertNull($criteria->search);
        $this->assertNull($criteria->status);
        $this->assertNull($criteria->departmentId);
        $this->assertNull($criteria->highlight);
        $this->assertSame(EmployeeSort::Name, $criteria->sort);
    }

    #[Test]
    public function it_normalises_the_search_term(): void
    {
        $this->assertSame('Ananya Rao', (new EmployeeCriteria(search: "  Ananya \n  Rao "))->search?->value);
        $this->assertNull((new EmployeeCriteria(search: " \t "))->search);
    }

    #[Test]
    public function it_carries_the_policy_cutoff_for_the_highlighted_filter(): void
    {
        $criteria = new EmployeeCriteria(
            status: EmploymentStatus::Active,
            departmentId: 3,
            highlight: new HighlightFilter(true, CalendarDate::fromString('2021-12-01')),
            sort: EmployeeSort::from('-joining_date'),
        );

        $highlight = $criteria->highlight;
        $this->assertNotNull($highlight);
        $this->assertTrue($highlight->highlighted);
        $this->assertSame('2021-12-01', $highlight->qualifyingJoinedBefore->toString());
        $this->assertSame(EmployeeSort::JoiningDateDesc, $criteria->sort);
    }

    #[Test]
    public function it_rejects_a_non_positive_department_id(): void
    {
        $this->expectException(InvalidEmployee::class);

        new EmployeeCriteria(departmentId: 0);
    }

    #[Test]
    public function every_api_sort_value_maps_to_a_sort(): void
    {
        foreach (['name', '-name', 'joining_date', '-joining_date', 'employee_code', '-employee_code', 'created_at', '-created_at'] as $value) {
            $this->assertSame($value, EmployeeSort::from($value)->value);
        }
    }

    #[Test]
    public function a_sort_outside_the_whitelist_is_rejected(): void
    {
        $this->expectException(ValueError::class);

        EmployeeSort::from('salary');
    }

    #[Test]
    public function employees_accept_optional_utc_timestamps(): void
    {
        $at = new DateTimeImmutable('2026-11-02 10:15:00', new DateTimeZone('UTC'));
        $employee = EmployeeTest::employee(createdAt: $at, updatedAt: $at);

        $this->assertSame($at, $employee->createdAt());
        $this->assertSame($at, $employee->updatedAt());
    }

    #[Test]
    public function employees_reject_non_utc_timestamps(): void
    {
        $this->expectException(InvalidTimestamp::class);

        EmployeeTest::employee(createdAt: new DateTimeImmutable('2026-11-02 15:45:00', new DateTimeZone('Asia/Kolkata')));
    }
}
