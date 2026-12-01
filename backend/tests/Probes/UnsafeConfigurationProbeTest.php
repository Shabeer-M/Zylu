<?php

namespace Tests\Probes;

use Illuminate\Foundation\Application;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * PROBE — not part of any configured test suite. Executed only in a PHPUnit subprocess by
 * Feature\Database\TestingDatabaseIsolationTest.
 *
 * Simulates a test that uses RefreshDatabase while the application is configured for a
 * different database. The guard in Tests\TestCase::setUpTraits() must abort before
 * RefreshDatabase migrates anything. The target name deliberately does not exist, so even a
 * broken guard could not modify a real database.
 */
class UnsafeConfigurationProbeTest extends TestCase
{
    use RefreshDatabase;

    public const UNSAFE_DATABASE = 'zylu_ems_guard_probe_does_not_exist';

    public function createApplication(): Application
    {
        $app = parent::createApplication();
        $app->make('config')->set('database.connections.mysql.database', self::UNSAFE_DATABASE);

        return $app;
    }

    #[Test]
    public function this_test_body_must_never_run(): void
    {
        $this->fail('The database guard did not stop an unsafe configuration before RefreshDatabase.');
    }
}
