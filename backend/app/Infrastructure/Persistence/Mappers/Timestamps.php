<?php

declare(strict_types=1);

namespace App\Infrastructure\Persistence\Mappers;

use DateTimeImmutable;
use DateTimeInterface;
use DateTimeZone;

/** Converts Eloquent timestamps to the domain's immutable UTC timestamps (M3 D2). */
final class Timestamps
{
    public static function toUtc(?DateTimeInterface $value): ?DateTimeImmutable
    {
        return $value === null
            ? null
            : DateTimeImmutable::createFromInterface($value)->setTimezone(new DateTimeZone('UTC'));
    }
}
