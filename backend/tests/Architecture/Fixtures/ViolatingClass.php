<?php

/*
 * FIXTURE — deliberately violates every architecture rule so SourceScannerTest can prove
 * each rule is detected. Never autoloaded or executed; excluded from Pint and Larastan.
 * The comment below must NOT be detected: use Illuminate\Http\Request; now();
 */

namespace Tests\Architecture\Fixtures;

use App\Infrastructure\Persistence\Models\EmployeeModel as PersistedEmployee;
use Cache;
use Carbon\{Carbon, CarbonImmutable as Immutable};
use DateTimeImmutable;
use DB;
use Illuminate\Support\Facades\Date;

final class ViolatingClass
{
    use \Illuminate\Support\Traits\Macroable;

    public function run(): void
    {
        $a = now();
        $b = Carbon::now();
        $c = Immutable::today();
        $d = new DateTimeImmutable();
        $e = new \DateTime('now');
        $f = date('Y-m-d');
        $g = Date::tomorrow();
        $h = \Illuminate\Support\Facades\Cache::get('key');
        $i = DB::table('employees');
        $j = PersistedEmployee::query();
        $k = \DB::table('departments');
        $l = \Log::info('facade alias used without import');
        $m = Cache::get('alias imported with use Cache;');
    }
}
