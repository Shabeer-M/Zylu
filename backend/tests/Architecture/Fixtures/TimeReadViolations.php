<?php

/*
 * FIXTURE — one implicit current-time read per line (inside run()). SourceScannerTest asserts
 * that every line marked "flag" is reported, with its line number. Never executed; excluded
 * from Pint and Larastan.
 */

namespace Tests\Architecture\Fixtures;

use Carbon\Carbon;
use DateTimeImmutable;
use Illuminate\Support\Facades\DB;

final class TimeReadViolations
{
    public function run(): void
    {
        $v01 = strtotime('now');                                           // flag
        $v02 = gmdate('Y-m-d');                                            // flag
        $v03 = mktime(0, 0, 0, 1, 1, 2020);                                // flag (default timezone)
        $v04 = gmmktime();                                                 // flag
        $v05 = date_create();                                              // flag
        $v06 = date_create_immutable('tomorrow');                          // flag
        $v07 = getdate();                                                  // flag
        $v08 = localtime();                                                // flag
        $v09 = idate('Y');                                                 // flag
        $v10 = gettimeofday();                                             // flag
        $v11 = DB::select('SELECT CURDATE() AS d');                        // flag (SQL)
        $v12 = DB::table('t')->whereRaw('created_at < NOW()')->get();      // flag (SQL)
        $v13 = new DateTimeImmutable('today');                             // flag
        $v14 = new DateTimeImmutable('+1 day');                            // flag
        $v15 = new DateTimeImmutable;                                      // flag (no parentheses)
        $v16 = new \DateTime('first day of next month');                   // flag
        $v17 = Carbon::parse('now');                                       // flag
        $v18 = Carbon::parse();                                            // flag
        $v19 = Carbon::create();                                           // flag
        $v20 = Carbon::createFromFormat('Y-m-d', '2020-02-29');            // flag (time-of-day from now)
        $v21 = DateTimeImmutable::createFromFormat('Y-m-d', '2020-02-29'); // flag (time-of-day from now)
        $v22 = Carbon::createFromDate(2020, 2, 29);                        // flag (time-of-day from now)
        $v23 = strtotime('+5 years');                                      // flag
        $v24 = DB::table('t')->where('d', '<', DB::raw('current_date'))->get(); // flag (SQL)
    }
}
