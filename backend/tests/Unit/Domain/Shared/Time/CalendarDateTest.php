<?php

namespace Tests\Unit\Domain\Shared\Time;

use App\Domain\Shared\Time\CalendarDate;
use App\Domain\Shared\Time\InvalidCalendarDate;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;

/**
 * Date-only value object with explicit, overflow-free calendar arithmetic (ADR-002 §1).
 */
class CalendarDateTest extends TestCase
{
    #[Test]
    public function it_parses_a_strict_iso_date_and_exposes_its_parts(): void
    {
        $date = CalendarDate::fromString('2020-02-29');

        $this->assertSame(2020, $date->year());
        $this->assertSame(2, $date->month());
        $this->assertSame(29, $date->day());
        $this->assertSame('2020-02-29', $date->toString());
        $this->assertSame('2020-02-29', (string) $date);
    }

    #[Test]
    public function it_builds_from_parts_and_formats_with_zero_padding(): void
    {
        $this->assertSame('0999-01-05', CalendarDate::of(999, 1, 5)->toString());
    }

    /**
     * @return array<string, array{0: string}>
     */
    public static function invalidStrings(): array
    {
        return [
            '29 Feb in a non-leap year' => ['2023-02-29'],
            '29 Feb in a century non-leap year' => ['2100-02-29'],
            '30 February' => ['2024-02-30'],
            '31 April' => ['2026-04-31'],
            'month 13' => ['2026-13-01'],
            'month 00' => ['2026-00-10'],
            'day 00' => ['2026-01-00'],
            'unpadded parts' => ['2026-1-1'],
            'year 0000' => ['0000-01-01'],
            'datetime instead of date' => ['2026-12-01 10:00:00'],
            'ISO with timezone' => ['2026-12-01T00:00:00+05:30'],
            'slashes' => ['2026/12/01'],
            'surrounding whitespace' => [' 2026-12-01'],
            'trailing newline' => ["2026-12-01\n"],
            'relative word' => ['today'],
            'empty string' => [''],
        ];
    }

    #[Test]
    #[DataProvider('invalidStrings')]
    public function it_rejects_anything_that_is_not_a_real_yyyy_mm_dd_date(string $input): void
    {
        $this->expectException(InvalidCalendarDate::class);

        CalendarDate::fromString($input);
    }

    /**
     * @return array<string, array{0: int, 1: int, 2: int}>
     */
    public static function invalidParts(): array
    {
        return [
            'non-leap 29 Feb' => [2025, 2, 29],
            'day 32' => [2026, 1, 32],
            'month 0' => [2026, 0, 1],
            'negative day' => [2026, 1, -1],
            'year 0' => [0, 1, 1],
            'year 10000' => [10000, 1, 1],
        ];
    }

    #[Test]
    #[DataProvider('invalidParts')]
    public function it_rejects_impossible_parts(int $year, int $month, int $day): void
    {
        $this->expectException(InvalidCalendarDate::class);

        CalendarDate::of($year, $month, $day);
    }

    /**
     * @return array<string, array{0: int, 1: bool}>
     */
    public static function leapYears(): array
    {
        return [
            '2024 divisible by 4' => [2024, true],
            '2025 not divisible by 4' => [2025, false],
            '1900 century not divisible by 400' => [1900, false],
            '2000 divisible by 400' => [2000, true],
            '2100 century not divisible by 400' => [2100, false],
            '2400 divisible by 400' => [2400, true],
        ];
    }

    #[Test]
    #[DataProvider('leapYears')]
    public function it_applies_the_gregorian_leap_year_rules(int $year, bool $leap): void
    {
        $this->assertSame($leap, CalendarDate::isLeapYear($year));
    }

    /**
     * Anniversary arithmetic: 29 February clamps to 28 February in non-leap target years (D2).
     *
     * @return array<string, array{0: string, 1: int, 2: string}>
     */
    public static function clampedAdditions(): array
    {
        return [
            'ordinary date' => ['2021-06-15', 5, '2026-06-15'],
            'end of month' => ['2021-11-30', 5, '2026-11-30'],
            '29 Feb into non-leap year' => ['2020-02-29', 5, '2025-02-28'],
            '29 Feb into leap year' => ['2020-02-29', 4, '2024-02-29'],
            '29 Feb into century non-leap year' => ['2020-02-29', 80, '2100-02-28'],
            '29 Feb into 400-year leap year' => ['1996-02-29', 4, '2000-02-29'],
            '28 Feb stays 28 Feb' => ['2019-02-28', 5, '2024-02-28'],
            '1 Mar stays 1 Mar' => ['2019-03-01', 5, '2024-03-01'],
            'zero years' => ['2020-02-29', 0, '2020-02-29'],
        ];
    }

    #[Test]
    #[DataProvider('clampedAdditions')]
    public function add_years_clamped_keeps_the_month_and_clamps_29_february(string $start, int $years, string $expected): void
    {
        $this->assertSame($expected, CalendarDate::fromString($start)->addYearsClamped($years)->toString());
    }

    /**
     * Cutoff arithmetic: 29 February rolls forward to 1 March in non-leap target years (ADR-002 §4).
     *
     * @return array<string, array{0: string, 1: int, 2: string}>
     */
    public static function rollingSubtractions(): array
    {
        return [
            'ordinary date' => ['2026-12-01', 5, '2021-12-01'],
            '29 Feb into non-leap year rolls to 1 Mar' => ['2024-02-29', 5, '2019-03-01'],
            '29 Feb into non-leap year (2028)' => ['2028-02-29', 5, '2023-03-01'],
            '29 Feb into leap year' => ['2028-02-29', 4, '2024-02-29'],
            '29 Feb into century non-leap year' => ['2104-02-29', 4, '2100-03-01'],
            '28 Feb stays 28 Feb' => ['2025-02-28', 5, '2020-02-28'],
            '1 Mar stays 1 Mar' => ['2025-03-01', 5, '2020-03-01'],
        ];
    }

    #[Test]
    #[DataProvider('rollingSubtractions')]
    public function sub_years_rolling_rolls_29_february_to_1_march(string $start, int $years, string $expected): void
    {
        $this->assertSame($expected, CalendarDate::fromString($start)->subYearsRolling($years)->toString());
    }

    #[Test]
    public function the_two_year_operations_differ_exactly_on_29_february(): void
    {
        $leapDay = CalendarDate::fromString('2024-02-29');

        $this->assertSame('2019-02-28', $leapDay->addYearsClamped(-5)->toString(), 'Anniversary semantics clamp backwards too.');
        $this->assertSame('2019-03-01', $leapDay->subYearsRolling(5)->toString(), 'Cutoff semantics roll forward.');
    }

    #[Test]
    public function negative_year_counts_are_rejected_by_sub_years_rolling(): void
    {
        $this->expectException(InvalidCalendarDate::class);

        CalendarDate::fromString('2026-12-01')->subYearsRolling(-1);
    }

    #[Test]
    public function year_arithmetic_outside_the_supported_range_is_rejected(): void
    {
        $this->expectException(InvalidCalendarDate::class);

        CalendarDate::fromString('9998-01-01')->addYearsClamped(5);
    }

    /**
     * @return array<string, array{0: string, 1: int}>
     */
    public static function outOfRangeYearOffsets(): array
    {
        return [
            'PHP_INT_MAX (would overflow integer addition)' => ['2026-12-01', PHP_INT_MAX],
            'PHP_INT_MIN' => ['2026-12-01', PHP_INT_MIN],
            'PHP_INT_MAX from the last supported year' => ['9999-12-31', PHP_INT_MAX],
            'PHP_INT_MIN from the first supported year' => ['0001-01-01', PHP_INT_MIN],
            'one past 9999' => ['2026-12-01', 7974],
            'one before 0001' => ['2026-12-01', -2026],
            'leap day one past 9999' => ['9996-02-29', 4],
        ];
    }

    #[Test]
    #[DataProvider('outOfRangeYearOffsets')]
    public function add_years_clamped_rejects_out_of_range_offsets_with_a_domain_exception(string $start, int $years): void
    {
        $this->expectException(InvalidCalendarDate::class);

        CalendarDate::fromString($start)->addYearsClamped($years);
    }

    /**
     * @return array<string, array{0: string, 1: int, 2: string}>
     */
    public static function supportedRangeEdges(): array
    {
        return [
            'positive offset up to 9999' => ['2026-12-01', 7973, '9999-12-01'],
            'negative offset down to 0001' => ['2026-12-01', -2025, '0001-12-01'],
            'negative offset, ordinary date' => ['2026-06-15', -5, '2021-06-15'],
            'negative offset, leap day into non-leap year clamps' => ['2024-02-29', -5, '2019-02-28'],
            'negative offset, leap day into leap year' => ['2024-02-29', -4, '2020-02-29'],
            'leap day clamped into 9999' => ['9996-02-29', 3, '9999-02-28'],
            'leap day clamped into 0001' => ['0004-02-29', -3, '0001-02-28'],
        ];
    }

    #[Test]
    #[DataProvider('supportedRangeEdges')]
    public function add_years_clamped_keeps_working_up_to_the_supported_range_edges(string $start, int $years, string $expected): void
    {
        $this->assertSame($expected, CalendarDate::fromString($start)->addYearsClamped($years)->toString());
    }

    #[Test]
    public function sub_years_rolling_rejects_php_int_max_with_a_domain_exception(): void
    {
        $this->expectException(InvalidCalendarDate::class);

        CalendarDate::fromString('2026-12-01')->subYearsRolling(PHP_INT_MAX);
    }

    #[Test]
    public function it_compares_dates_on_the_calendar(): void
    {
        $earlier = CalendarDate::fromString('2025-12-31');
        $later = CalendarDate::fromString('2026-01-01');

        $this->assertTrue($earlier->isBefore($later));
        $this->assertFalse($later->isBefore($earlier));
        $this->assertTrue($later->isAfter($earlier));
        $this->assertFalse($earlier->isAfter($earlier));
        $this->assertTrue($earlier->equals(CalendarDate::of(2025, 12, 31)));
        $this->assertFalse($earlier->equals($later));
        $this->assertSame(-1, $earlier->compareTo($later));
        $this->assertSame(1, $later->compareTo($earlier));
        $this->assertSame(0, $later->compareTo(CalendarDate::of(2026, 1, 1)));
        $this->assertTrue($earlier->isOnOrBefore($earlier));
        $this->assertTrue($earlier->isOnOrBefore($later));
        $this->assertFalse($later->isOnOrBefore($earlier));
    }

    #[Test]
    public function it_is_immutable(): void
    {
        $original = CalendarDate::fromString('2020-02-29');

        $shifted = $original->addYearsClamped(5);
        $original->subYearsRolling(1);

        $this->assertNotSame($original, $shifted);
        $this->assertSame('2020-02-29', $original->toString());
    }
}
