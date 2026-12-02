<?php

declare(strict_types=1);

namespace App\Infrastructure\Time;

use App\Domain\Shared\Time\CalendarDate;
use App\Domain\Shared\Time\Clock;
use Carbon\CarbonImmutable;
use DateTimeZone;
use InvalidArgumentException;
use Throwable;

/**
 * The real Clock: the current instant converted explicitly to the business timezone
 * (config app.business_timezone, Asia/Kolkata), so PHP's default timezone never matters.
 *
 * This is the only place that reads the current time for business purposes (ADR-002 §2, §9).
 * It reads it through Carbon so tests can freeze the instant with Carbon::setTestNow().
 */
final class SystemClock implements Clock
{
    private readonly DateTimeZone $businessTimezone;

    public function __construct(string $businessTimezone)
    {
        try {
            $this->businessTimezone = new DateTimeZone($businessTimezone);
        } catch (Throwable $exception) {
            throw new InvalidArgumentException(sprintf('Invalid business timezone "%s".', $businessTimezone), 0, $exception);
        }
    }

    public function today(): CalendarDate
    {
        $local = CarbonImmutable::now()->setTimezone($this->businessTimezone);

        return CalendarDate::of($local->year, $local->month, $local->day);
    }
}
