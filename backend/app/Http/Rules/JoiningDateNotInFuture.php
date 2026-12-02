<?php

declare(strict_types=1);

namespace App\Http\Rules;

use App\Application\Shared\BusinessDate;
use App\Domain\Shared\Time\CalendarDate;
use App\Domain\Shared\Time\InvalidCalendarDate;
use Closure;
use Illuminate\Contracts\Validation\ValidationRule;

/**
 * joining_date ≤ the request's business date (BR-10, ADR-002 §3). Laravel's `before_or_equal:today`
 * would use UTC; this reads the request-scoped BusinessDate, the same date used for is_highlighted
 * and meta.as_of. Format validity is checked separately by `date_format:Y-m-d`.
 */
final class JoiningDateNotInFuture implements ValidationRule
{
    public function __construct(private readonly BusinessDate $businessDate) {}

    public function validate(string $attribute, mixed $value, Closure $fail): void
    {
        try {
            $date = CalendarDate::fromString((string) $value);
        } catch (InvalidCalendarDate) {
            return;
        }

        if ($date->isAfter($this->businessDate->today())) {
            $fail('The joining date must not be in the future.');
        }
    }
}
