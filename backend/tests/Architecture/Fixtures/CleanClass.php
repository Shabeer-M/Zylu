<?php

/*
 * FIXTURE — compliant code that resembles violations, to prove SourceScannerTest has no
 * false positives: "now()" in strings and comments, methods named now/date, explicit dates,
 * closures with `use`, and a trait conflict block.
 */

namespace Tests\Architecture\Fixtures;

use App\Domain\Shared\Time\CalendarDate;
use DateTimeImmutable;

final class CleanClass
{
    use SomeTrait {
        SomeTrait::helper as private traitHelper;
    }

    private string $note = 'call now() later';

    public function run(CalendarDate $today): void
    {
        $explicit = new DateTimeImmutable('2020-02-29');
        $method = $this->now();
        $static = self::date();
        $closure = function () use ($explicit): DateTimeImmutable {
            return $explicit;
        };
        // Carbon::now() inside a comment is ignored.
    }

    private function now(): int
    {
        return 1;
    }

    private static function date(): string
    {
        return '2026-12-01';
    }
}
