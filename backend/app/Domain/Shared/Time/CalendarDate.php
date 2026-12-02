<?php

declare(strict_types=1);

namespace App\Domain\Shared\Time;

use Stringable;

/**
 * An immutable calendar date (year, month, day) with no time of day and no timezone.
 *
 * All arithmetic is explicit integer arithmetic on the Gregorian calendar (ADR-002 §1). It
 * deliberately avoids DateTime::modify(), DateInterval and Carbon, whose implicit overflow
 * (e.g. 29 Feb + 1 year = 1 Mar) would silently change the business rule.
 */
final class CalendarDate implements Stringable
{
    private const MIN_YEAR = 1;

    private const MAX_YEAR = 9999;

    private function __construct(
        private readonly int $year,
        private readonly int $month,
        private readonly int $day,
    ) {}

    /**
     * @throws InvalidCalendarDate when the parts do not form a real date in years 0001-9999
     */
    public static function of(int $year, int $month, int $day): self
    {
        if ($year < self::MIN_YEAR || $year > self::MAX_YEAR || ! checkdate($month, $day, $year)) {
            throw InvalidCalendarDate::impossible($year, $month, $day);
        }

        return new self($year, $month, $day);
    }

    /**
     * Parses a strict "YYYY-MM-DD" string (no time, offset or surrounding whitespace).
     *
     * @throws InvalidCalendarDate
     */
    public static function fromString(string $value): self
    {
        if (preg_match('/^(\d{4})-(\d{2})-(\d{2})$/D', $value, $parts) !== 1) {
            throw InvalidCalendarDate::unparsable($value);
        }

        return self::of((int) $parts[1], (int) $parts[2], (int) $parts[3]);
    }

    public static function isLeapYear(int $year): bool
    {
        return ($year % 4 === 0 && $year % 100 !== 0) || $year % 400 === 0;
    }

    public function year(): int
    {
        return $this->year;
    }

    public function month(): int
    {
        return $this->month;
    }

    public function day(): int
    {
        return $this->day;
    }

    /**
     * Anniversary arithmetic: same month and day, $years later (or earlier when negative).
     * 29 February becomes 28 February when the target year is not a leap year (D2).
     *
     * @throws InvalidCalendarDate when the result falls outside years 0001-9999
     */
    public function addYearsClamped(int $years): self
    {
        // Validate the offset before adding: `$this->year + $years` would overflow to a float for
        // offsets near PHP_INT_MAX (a TypeError under strict types). Both bounds are small, so
        // computing them cannot overflow.
        if ($years > self::MAX_YEAR - $this->year || $years < self::MIN_YEAR - $this->year) {
            throw new InvalidCalendarDate(sprintf(
                'Adding %d years to %s falls outside the supported years 0001-9999.',
                $years,
                $this->toString(),
            ));
        }

        $targetYear = $this->year + $years;

        if ($this->isLeapDay() && ! self::isLeapYear($targetYear)) {
            return self::of($targetYear, 2, 28);
        }

        return self::of($targetYear, $this->month, $this->day);
    }

    /**
     * Cutoff arithmetic: same month and day, $years earlier.
     * 29 February becomes 1 March when the target year is not a leap year, which keeps
     * `joining < today.subYearsRolling(5)` equivalent to `today > joining.addYearsClamped(5)`
     * (ADR-002 §4). Not interchangeable with addYearsClamped().
     *
     * @throws InvalidCalendarDate when $years is negative or the result falls outside years 0001-9999
     */
    public function subYearsRolling(int $years): self
    {
        if ($years < 0) {
            throw InvalidCalendarDate::negativeYears($years);
        }

        $targetYear = $this->year - $years;

        if ($this->isLeapDay() && ! self::isLeapYear($targetYear)) {
            return self::of($targetYear, 3, 1);
        }

        return self::of($targetYear, $this->month, $this->day);
    }

    /**
     * @return int -1, 0 or 1
     */
    public function compareTo(self $other): int
    {
        return [$this->year, $this->month, $this->day] <=> [$other->year, $other->month, $other->day];
    }

    public function isBefore(self $other): bool
    {
        return $this->compareTo($other) < 0;
    }

    public function isAfter(self $other): bool
    {
        return $this->compareTo($other) > 0;
    }

    public function isOnOrBefore(self $other): bool
    {
        return $this->compareTo($other) <= 0;
    }

    public function equals(self $other): bool
    {
        return $this->compareTo($other) === 0;
    }

    public function toString(): string
    {
        return sprintf('%04d-%02d-%02d', $this->year, $this->month, $this->day);
    }

    public function __toString(): string
    {
        return $this->toString();
    }

    private function isLeapDay(): bool
    {
        return $this->month === 2 && $this->day === 29;
    }
}
