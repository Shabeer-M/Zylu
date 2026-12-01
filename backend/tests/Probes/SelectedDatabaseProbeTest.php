<?php

namespace Tests\Probes;

use Illuminate\Support\Facades\DB;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * PROBE — not part of any configured test suite. Executed only in a PHPUnit subprocess by
 * Feature\Database\TestingDatabaseIsolationTest, under deliberately hostile environment
 * variables, to prove the effective database is still zylu_ems_testing.
 *
 * Configuration is asserted BEFORE any connection is opened, so a broken safeguard fails
 * here without ever connecting to another database.
 */
class SelectedDatabaseProbeTest extends TestCase
{
    #[Test]
    public function the_effective_database_is_the_testing_schema(): void
    {
        $this->assertSame('mysql', config('database.default'));
        $this->assertSame('zylu_ems_testing', config('database.connections.mysql.database'));
        $this->assertSame('zylu_ems_testing', DB::connection()->getConfig('database'));

        $this->requireTestingDatabaseCredentials();

        $selected = DB::selectOne('select database() as name');
        $this->assertNotNull($selected);
        $this->assertSame('zylu_ems_testing', $selected->name);
    }
}
