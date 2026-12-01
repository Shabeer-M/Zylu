<?php

/*
 * FIXTURE — legitimate, deterministic date handling that must NOT be reported as a
 * current-time read. Never executed; excluded from Pint and Larastan.
 */

namespace Tests\Architecture\Fixtures;

use Carbon\Carbon;
use DateTimeImmutable;
use DateTimeZone;

final class TimeReadAllowed
{
    public function run(string $input): void
    {
        $a = new DateTimeImmutable('2020-02-29');
        $b = new DateTimeImmutable('2026-12-01 09:30:00');
        $c = new DateTimeImmutable('2026-11-30T19:00:00Z', new DateTimeZone('UTC'));
        $d = new DateTimeImmutable('2026-12-01T00:30:00+05:30');
        $e = new DateTimeImmutable('@1764547200');
        $f = new DateTimeImmutable($input);                                   // dynamic: parsing given input
        $g = DateTimeImmutable::createFromFormat('!Y-m-d', '2020-02-29');    // "!" resets unspecified fields
        $h = DateTimeImmutable::createFromFormat('Y-m-d|', '2020-02-29');    // "|" resets unspecified fields
        $i = Carbon::parse('2024-02-29');
        $j = Carbon::create(2020, 2, 29, 0, 0, 0, 'Asia/Kolkata');
        $k = date_create_immutable('2028-02-29');
        $l = strtotime('2020-02-29 00:00:00 UTC');
        $m = checkdate(2, 29, 2023);
        $n = 'The column is called created_at; call now() later.';          // prose, not SQL
        $o = $this->date();                                                   // method, not the global date()
        $p = self::now();                                                     // static method of this class
    }

    private function date(): string
    {
        return '2026-12-01';
    }

    private static function now(): int
    {
        return 0;
    }
}
