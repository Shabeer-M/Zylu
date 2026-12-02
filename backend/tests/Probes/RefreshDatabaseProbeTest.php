<?php

namespace Tests\Probes;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * PROBE — not part of any configured test suite. Executed in a PHPUnit subprocess by
 * Feature\Database\DatabaseCredentialsSkipTest to prove that a RefreshDatabase test is SKIPPED
 * (not errored) when DB_PASSWORD is missing, and runs against zylu_ems_testing when it is set.
 */
class RefreshDatabaseProbeTest extends TestCase
{
    use RefreshDatabase;

    #[Test]
    public function it_runs_against_the_testing_schema(): void
    {
        $selected = DB::selectOne('select database() as name');

        $this->assertNotNull($selected);
        $this->assertSame('zylu_ems_testing', $selected->name);
    }
}
