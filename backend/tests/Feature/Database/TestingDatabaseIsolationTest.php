<?php

namespace Tests\Feature\Database;

use Illuminate\Support\Facades\DB;
use PHPUnit\Framework\Attributes\Test;
use Symfony\Component\Process\Process;
use Tests\Probes\UnsafeConfigurationProbeTest;
use Tests\TestCase;

/**
 * PR #1 review, finding M1: PHPUnit must never touch the development database.
 *
 * The subprocess tests run a real `vendor/bin/phpunit` (same phpunit.xml) against the probes in
 * tests/Probes with hostile environment variables, which is the only faithful way to test how
 * PHPUnit and Laravel resolve the environment at bootstrap.
 */
class TestingDatabaseIsolationTest extends TestCase
{
    #[Test]
    public function the_testing_environment_resolves_to_zylu_ems_testing(): void
    {
        $this->assertSame('mysql', config('database.default'));
        $this->assertSame('zylu_ems_testing', DB::connection()->getConfig('database'));
        $this->assertSame('mysql', DB::connection()->getDriverName());
    }

    #[Test]
    public function the_actual_selected_database_is_zylu_ems_testing(): void
    {
        $this->requireTestingDatabaseCredentials();

        $selected = DB::selectOne('select database() as name');

        $this->assertNotNull($selected);
        $this->assertSame('zylu_ems_testing', $selected->name);
    }

    #[Test]
    public function an_exported_development_database_cannot_redirect_phpunit(): void
    {
        $process = $this->runProbe('tests/Probes/SelectedDatabaseProbeTest.php', [
            'DB_DATABASE' => 'zylu_ems',
            'DB_CONNECTION' => 'sqlite',
        ]);

        $output = $process->getOutput().$process->getErrorOutput();

        $this->assertSame(0, $process->getExitCode(), "The probe failed, so the exported variables redirected the suite:\n".$output);
        $this->assertStringNotContainsString('zylu_ems"', $output);
    }

    #[Test]
    public function an_exported_database_url_cannot_redirect_phpunit(): void
    {
        // PR #3 review, Finding 1: DB_URL overrode the forced DB_DATABASE at connection level.
        $process = $this->runProbe('tests/Probes/SelectedDatabaseProbeTest.php', [
            'DB_URL' => 'mysql://127.0.0.1:3306/zylu_ems',
        ]);

        $output = $process->getOutput().$process->getErrorOutput();

        $this->assertSame(0, $process->getExitCode(), "The probe failed, so DB_URL redirected the suite:\n".$output);
    }

    #[Test]
    public function an_unsafe_database_configuration_aborts_before_refresh_database_runs(): void
    {
        $process = $this->runProbe('tests/Probes/UnsafeConfigurationProbeTest.php');
        $output = $process->getOutput().$process->getErrorOutput();

        $this->assertNotSame(0, $process->getExitCode(), "The unsafe probe was expected to fail:\n".$output);
        $this->assertStringContainsString('Refusing to run tests against an unsafe database configuration', $output);
        $this->assertStringContainsString(UnsafeConfigurationProbeTest::UNSAFE_DATABASE, $output);
        // RefreshDatabase never ran: it would have failed with "Unknown database" (SQLSTATE 1049) instead.
        $this->assertStringNotContainsString('Unknown database', $output);
        $this->assertStringNotContainsString('1049', $output);
        $this->assertStringNotContainsString('The database guard did not stop', $output);
    }

    /**
     * @param  array<string, string>  $environment
     */
    private function runProbe(string $probe, array $environment = []): Process
    {
        $process = new Process(
            [PHP_BINARY, 'vendor/bin/phpunit', '--no-coverage', $probe],
            base_path(),
            $environment,
            timeout: 120,
        );
        $process->run();

        return $process;
    }
}
