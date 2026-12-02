<?php

declare(strict_types=1);

namespace App\Domain\Shared\Time;

use InvalidArgumentException;

final class InvalidCalendarDate extends InvalidArgumentException
{
    public static function unparsable(string $value): self
    {
        return new self(sprintf('"%s" is not a valid calendar date in YYYY-MM-DD format.', $value));
    }

    public static function impossible(int $year, int $month, int $day): self
    {
        return new self(sprintf('%04d-%02d-%02d is not a real calendar date (supported years 0001-9999).', $year, $month, $day));
    }

    public static function negativeYears(int $years): self
    {
        return new self(sprintf('Cannot subtract a negative number of years (%d).', $years));
    }
}
