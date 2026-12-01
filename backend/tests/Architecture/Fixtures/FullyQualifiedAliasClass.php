<?php

/*
 * FIXTURE — Laravel facade aliases used ONLY through fully-qualified global names, with no
 * `use` imports, to prove `\DB::table()` and `\Log::info()` are detected on their own.
 * Never executed; excluded from Pint and Larastan.
 */

namespace Tests\Architecture\Fixtures;

final class FullyQualifiedAliasClass
{
    public function run(): void
    {
        \DB::table('employees')->get();
        \Log::info('facade alias without import');
    }
}
