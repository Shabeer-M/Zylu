<?php

namespace Tests\Unit\Domain\Employee;

use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Employee\Services\LongServiceHighlightPolicy;
use App\Domain\Shared\Time\CalendarDate;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;

/**
 * BR-1..BR-4 and ADR-002: highlighted iff ACTIVE and today is strictly after the fifth
 * calendar anniversary (29 Feb → 28 Feb in non-leap years). Expected values below are
 * worked out by hand from the business rule, not computed from the implementation.
 */
class LongServiceHighlightPolicyTest extends TestCase
{
    private LongServiceHighlightPolicy $policy;

    protected function setUp(): void
    {
        $this->policy = new LongServiceHighlightPolicy;
    }

    /**
     * TESTING_STRATEGY §4 boundary matrix plus the M2 brief's examples.
     *
     * @return array<string, array{0: string, 1: string, 2: EmploymentStatus, 3: bool, 4: int}>
     */
    public static function boundaryMatrix(): array
    {
        $active = EmploymentStatus::Active;
        $inactive = EmploymentStatus::Inactive;

        return [
            // joining, today, status, highlighted, completed years
            '1 six years' => ['2020-12-01', '2026-12-01', $active, true, 6],
            '2 exactly five years' => ['2021-12-01', '2026-12-01', $active, false, 5],
            '3 five years and one day' => ['2021-11-30', '2026-12-01', $active, true, 5],
            '4 one day short of five years' => ['2021-12-02', '2026-12-01', $active, false, 4],
            '5 four years' => ['2022-12-01', '2026-12-01', $active, false, 4],
            '6 inactive eight years' => ['2018-12-01', '2026-12-01', $inactive, false, 8],
            '7 inactive two years' => ['2024-12-01', '2026-12-01', $inactive, false, 2],
            '8 leap joiner on non-leap anniversary (28 Feb)' => ['2020-02-29', '2025-02-28', $active, false, 5],
            '9 leap joiner day after non-leap anniversary' => ['2020-02-29', '2025-03-01', $active, true, 5],
            '10 leap joiner day before non-leap anniversary' => ['2020-02-29', '2025-02-27', $active, false, 4],
            '11 28 Feb joiner evaluated on 29 Feb (leap today)' => ['2019-02-28', '2024-02-29', $active, true, 5],
            '12 1 Mar joiner evaluated on 29 Feb' => ['2019-03-01', '2024-02-29', $active, false, 4],
            '13 leap joiner, next cycle, anniversary day' => ['2024-02-29', '2029-02-28', $active, false, 5],
            '14 joined today' => ['2026-12-01', '2026-12-01', $active, false, 0],
            '15 leap joiner on a leap-year date, 8 years' => ['2016-02-29', '2024-02-29', $active, true, 8],
            'brief: 28 Feb joiner on 29 Feb 2028' => ['2023-02-28', '2028-02-29', $active, true, 5],
            'brief: mid-year exactly five years' => ['2021-06-15', '2026-06-15', $active, false, 5],
            'brief: mid-year five years and one day' => ['2021-06-15', '2026-06-16', $active, true, 5],
            'active, less than five years' => ['2023-01-10', '2026-12-01', $active, false, 3],
            // A 29 Feb joiner's 5th anniversary always falls in a non-leap year (leap + 5); leap-year
            // anniversaries (4th, 8th) are covered by rows 15 and 'anniversary in leap year, on 29 Feb'.
            'earlier leap joiner, day after clamped anniversary' => ['2004-02-29', '2009-03-01', $active, true, 5],
            'leap joiner, anniversary in leap year, on 29 Feb' => ['2020-02-29', '2024-02-29', $active, false, 4],
            'century non-leap anniversary day (2100-02-28)' => ['2096-02-29', '2101-02-28', $active, false, 5],
            'century non-leap, day after' => ['2096-02-29', '2101-03-01', $active, true, 5],
            'inactive exactly on the qualifying day' => ['2021-11-30', '2026-12-01', $inactive, false, 5],
        ];
    }

    #[Test]
    #[DataProvider('boundaryMatrix')]
    public function it_highlights_only_active_employees_strictly_past_their_fifth_anniversary(
        string $joining,
        string $today,
        EmploymentStatus $status,
        bool $highlighted,
        int $completedYears,
    ): void {
        $joiningDate = CalendarDate::fromString($joining);
        $todayDate = CalendarDate::fromString($today);

        $this->assertSame($highlighted, $this->policy->isHighlighted($status, $joiningDate, $todayDate));
        $this->assertSame($completedYears, $this->policy->completedYears($joiningDate, $todayDate));
    }

    #[Test]
    public function exactly_five_years_does_not_qualify_but_one_more_day_does(): void
    {
        $joined = CalendarDate::fromString('2021-06-15');

        $this->assertFalse($this->policy->isHighlighted(EmploymentStatus::Active, $joined, CalendarDate::fromString('2026-06-15')));
        $this->assertTrue($this->policy->isHighlighted(EmploymentStatus::Active, $joined, CalendarDate::fromString('2026-06-16')));
    }

    #[Test]
    public function inactive_employees_are_never_highlighted_however_long_they_served(): void
    {
        $joined = CalendarDate::fromString('1990-01-01');

        $this->assertFalse($this->policy->isHighlighted(EmploymentStatus::Inactive, $joined, CalendarDate::fromString('2026-12-01')));
        $this->assertTrue($this->policy->isHighlighted(EmploymentStatus::Active, $joined, CalendarDate::fromString('2026-12-01')));
    }

    #[Test]
    public function a_future_joining_date_is_not_highlighted_and_has_zero_completed_years(): void
    {
        $joining = CalendarDate::fromString('2027-01-15');
        $today = CalendarDate::fromString('2026-12-01');

        $this->assertFalse($this->policy->isHighlighted(EmploymentStatus::Active, $joining, $today));
        $this->assertSame(0, $this->policy->completedYears($joining, $today));
    }

    /**
     * CodeRabbit review on PR #2: the fifth anniversary must only be computed once five years are
     * complete, so joining dates whose anniversary would fall beyond year 9999 never throw.
     *
     * @return array<string, array{0: string, 1: string, 2: EmploymentStatus, 3: bool, 4: int}>
     */
    public static function nearTheMaximumSupportedYear(): array
    {
        $active = EmploymentStatus::Active;

        return [
            'future joining date, anniversary would be 10001' => ['9996-01-01', '2026-12-01', $active, false, 0],
            'future joining date on the last supported day' => ['9999-12-31', '2026-12-01', $active, false, 0],
            'not five years yet, anniversary would be 10000' => ['9995-06-15', '9999-06-14', $active, false, 3],
            'leap joiner not five years yet, anniversary would be 10001' => ['9996-02-29', '9999-12-31', $active, false, 3],
            'exactly five years at the top of the range' => ['9994-06-15', '9999-06-15', $active, false, 5],
            'five years and one day at the top of the range' => ['9994-06-15', '9999-06-16', $active, true, 5],
            'leap joiner on clamped anniversary near the top' => ['9992-02-29', '9997-02-28', $active, false, 5],
            'leap joiner day after clamped anniversary near the top' => ['9992-02-29', '9997-03-01', $active, true, 5],
            'inactive future joiner' => ['9996-01-01', '2026-12-01', EmploymentStatus::Inactive, false, 0],
        ];
    }

    #[Test]
    #[DataProvider('nearTheMaximumSupportedYear')]
    public function it_never_computes_an_unrepresentable_anniversary(
        string $joining,
        string $today,
        EmploymentStatus $status,
        bool $highlighted,
        int $completedYears,
    ): void {
        $joiningDate = CalendarDate::fromString($joining);
        $todayDate = CalendarDate::fromString($today);

        $this->assertSame($highlighted, $this->policy->isHighlighted($status, $joiningDate, $todayDate));
        $this->assertSame($completedYears, $this->policy->completedYears($joiningDate, $todayDate));
    }

    #[Test]
    public function completed_years_never_count_365_day_blocks(): void
    {
        // 2019-03-01 → 2024-02-29 spans 1826 days (> 5 × 365) because of the 2020 and 2024 leap days,
        // yet the fifth anniversary (2024-03-01) has not arrived: a 365-day approximation would say 5.
        $joining = CalendarDate::fromString('2019-03-01');
        $today = CalendarDate::fromString('2024-02-29');

        $this->assertSame(4, $this->policy->completedYears($joining, $today));
        $this->assertFalse($this->policy->isHighlighted(EmploymentStatus::Active, $joining, $today));
    }

    #[Test]
    public function the_fifth_anniversary_clamps_29_february(): void
    {
        $this->assertSame('2025-02-28', $this->policy->fifthAnniversary(CalendarDate::fromString('2020-02-29'))->toString());
        $this->assertSame('2029-03-01', $this->policy->fifthAnniversary(CalendarDate::fromString('2024-03-01'))->toString());
    }

    /**
     * @return array<string, array{0: string, 1: string}>
     */
    public static function cutoffs(): array
    {
        return [
            'ordinary day' => ['2026-12-01', '2021-12-01'],
            'today 29 Feb rolls cutoff to 1 Mar' => ['2028-02-29', '2023-03-01'],
            'today 29 Feb 2024' => ['2024-02-29', '2019-03-01'],
            'today 28 Feb' => ['2025-02-28', '2020-02-28'],
            'today 1 Mar' => ['2025-03-01', '2020-03-01'],
        ];
    }

    #[Test]
    #[DataProvider('cutoffs')]
    public function the_exclusive_joining_cutoff_uses_rolling_subtraction(string $today, string $cutoff): void
    {
        $this->assertSame($cutoff, $this->policy->qualifyingJoinedBefore(CalendarDate::fromString($today))->toString());
    }

    #[Test]
    public function the_rolling_cutoff_differs_from_a_clamped_one_exactly_where_it_matters(): void
    {
        // today 2028-02-29: a 2023-02-28 joiner qualifies (anniversary 2028-02-28 < today).
        // A clamped cutoff (2023-02-28) would wrongly exclude them; the rolling cutoff (2023-03-01) includes them.
        $today = CalendarDate::fromString('2028-02-29');
        $joiner = CalendarDate::fromString('2023-02-28');

        $this->assertTrue($this->policy->isHighlighted(EmploymentStatus::Active, $joiner, $today));
        $this->assertTrue($joiner->isBefore($this->policy->qualifyingJoinedBefore($today)));
    }

    /**
     * ADR-002 §6: for every (joining, today), `joining < cutoff(today)` ⇔ highlighted (for active employees).
     * Covers every day 2022–2030 against every joining date within 45 days of its five-year boundary,
     * which includes every 28 Feb / 29 Feb / 1 Mar transition in the range.
     */
    #[Test]
    public function the_database_cutoff_is_equivalent_to_the_per_employee_rule(): void
    {
        $mismatches = [];
        $checked = 0;
        $today = CalendarDate::fromString('2022-01-01');
        $end = CalendarDate::fromString('2030-12-31');

        while ($today->isOnOrBefore($end)) {
            $cutoff = $this->policy->qualifyingJoinedBefore($today);
            $joining = self::addDays($cutoff, -45);

            for ($offset = -45; $offset <= 45; $offset++) {
                $highlighted = $this->policy->isHighlighted(EmploymentStatus::Active, $joining, $today);

                if ($highlighted !== $joining->isBefore($cutoff)) {
                    $mismatches[] = "joining {$joining} today {$today}";
                }

                $checked++;
                $joining = self::addDays($joining, 1);
            }

            $today = self::addDays($today, 1);
        }

        $this->assertGreaterThan(290_000, $checked);
        $this->assertSame([], array_slice($mismatches, 0, 10), count($mismatches).' mismatches');
    }

    /**
     * Test-only day stepping via PHP's DateTimeImmutable in UTC, independent of the code under test.
     */
    private static function addDays(CalendarDate $date, int $days): CalendarDate
    {
        $shifted = (new \DateTimeImmutable($date->toString().' 00:00:00', new \DateTimeZone('UTC')))
            ->modify(sprintf('%+d days', $days));

        return CalendarDate::fromString($shifted->format('Y-m-d'));
    }
}
