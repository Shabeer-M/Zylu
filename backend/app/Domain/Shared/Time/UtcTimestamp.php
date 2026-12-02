<?php

declare(strict_types=1);

namespace App\Domain\Shared\Time;

use DateTimeImmutable;

/**
 * Stored timestamps (created_at / updated_at) are always UTC (docs/DATABASE_DESIGN.md §9).
 */
final class UtcTimestamp
{
    private const UTC_NAMES = ['UTC', 'Z', '+00:00'];

    public static function assert(?DateTimeImmutable $timestamp, string $attribute): void
    {
        if ($timestamp !== null && ! in_array($timestamp->getTimezone()->getName(), self::UTC_NAMES, true)) {
            throw new InvalidTimestamp(sprintf(
                'The %s timestamp must be in UTC, %s given.',
                $attribute,
                $timestamp->getTimezone()->getName(),
            ));
        }
    }
}
