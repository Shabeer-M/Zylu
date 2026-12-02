<?php

namespace Tests\Unit\Domain\Department;

use App\Domain\Department\Entities\Department;
use App\Domain\Department\Enums\DepartmentSort;
use App\Domain\Department\Exceptions\InvalidDepartment;
use App\Domain\Department\ValueObjects\DepartmentCriteria;
use App\Domain\Department\ValueObjects\DepartmentSummary;
use App\Domain\Shared\Time\InvalidTimestamp;
use DateTimeImmutable;
use DateTimeZone;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;

class DepartmentTest extends TestCase
{
    #[Test]
    public function it_holds_its_attributes_and_optional_utc_timestamps(): void
    {
        $created = new DateTimeImmutable('2026-11-01 00:00:00', new DateTimeZone('UTC'));
        $department = new Department(3, 'Engineering', 'Product engineering.', $created, $created);

        $this->assertSame(3, $department->id());
        $this->assertSame('Engineering', $department->name());
        $this->assertSame('Product engineering.', $department->description());
        $this->assertSame($created, $department->createdAt());
        $this->assertNull((new Department(null, 'Design', null))->updatedAt());
    }

    #[Test]
    public function it_rejects_a_blank_name(): void
    {
        $this->expectException(InvalidDepartment::class);

        new Department(null, '   ', null);
    }

    #[Test]
    public function it_rejects_a_non_positive_id(): void
    {
        $this->expectException(InvalidDepartment::class);

        new Department(0, 'Design', null);
    }

    #[Test]
    public function it_rejects_timestamps_that_are_not_utc(): void
    {
        $this->expectException(InvalidTimestamp::class);

        new Department(1, 'Design', null, new DateTimeImmutable('2026-11-01 05:30:00', new DateTimeZone('Asia/Kolkata')));
    }

    #[Test]
    public function a_summary_pairs_a_department_with_a_non_negative_employee_count(): void
    {
        $summary = new DepartmentSummary(new Department(3, 'Engineering', null), 18);

        $this->assertSame(18, $summary->employeesCount);
        $this->assertSame('Engineering', $summary->department->name());

        $this->expectException(InvalidDepartment::class);
        new DepartmentSummary(new Department(3, 'Engineering', null), -1);
    }

    #[Test]
    public function criteria_normalise_the_search_term_and_default_to_name_order(): void
    {
        $criteria = new DepartmentCriteria(search: "  Human \t Resources ");

        $this->assertSame('Human Resources', $criteria->search?->value);
        $this->assertSame(DepartmentSort::Name, $criteria->sort);
        $this->assertNull((new DepartmentCriteria(search: '   '))->search);
        $this->assertSame(DepartmentSort::CreatedAtDesc, DepartmentSort::from('-created_at'));
    }
}
