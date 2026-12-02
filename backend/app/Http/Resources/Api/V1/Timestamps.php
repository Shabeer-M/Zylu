<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use DateTimeImmutable;
use DateTimeZone;

/** ISO-8601 UTC with a Z suffix, as every API timestamp (API_SPECIFICATION header). */
final class Timestamps
{
    public static function format(?DateTimeImmutable $instant): ?string
    {
        return $instant?->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d\TH:i:s\Z');
    }
}
