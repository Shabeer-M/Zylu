<?php

namespace Tests\Feature\Database;

use PHPUnit\Framework\Attributes\Test;
use Symfony\Component\Process\Process;
use Tests\TestCase;

/**
 * M3 decision D5: database-trait tests (RefreshDatabase etc.) are skipped with a reason when
 * DB_PASSWORD is not exported, instead of erroring with "access denied" before the test body
 * runs. The TestingDatabaseGuard still runs first and is not weakened.
 */
class DatabaseCredentialsSkipTest extends TestCase
{
    #[Test]
    public function a_refresh_database_test_is_skipped_without_db_password(): void
    {
        $process = $this->runProbe(['DB_PASSWORD' => '']);
        $output = $process->getOutput().$process->getErrorOutput();

        $this->assertSame(0, $process->getExitCode(), "A skip must not fail the run:\n".$output);
        $this->assertMatchesRegularExpression('/"skipped":\s*1|Skipped:\s*1|OK, but some tests were skipped/', $output, $output);
        $this->assertStringNotContainsString('Access denied', $output);
    }

    #[Test]
    public function the_safety_guard_still_runs_before_the_credentials_skip(): void
    {
        // An unsafe database must still be REFUSED (failure), not merely skipped, even without a password.
        $process = $this->runProbe(['DB_PASSWORD' => ''], 'tests/Probes/UnsafeConfigurationProbeTest.php');
        $output = $process->getOutput().$process->getErrorOutput();

        $this->assertNotSame(0, $process->getExitCode(), $output);
        $this->assertStringContainsString('Refusing to run tests against an unsafe database configuration', $output);
    }

    #[Test]
    public function a_refresh_database_test_runs_against_the_testing_schema_with_db_password(): void
    {
        $this->requireTestingDatabaseCredentials();

        $process = $this->runProbe();
        $output = $process->getOutput().$process->getErrorOutput();

        $this->assertSame(0, $process->getExitCode(), $output);
        $this->assertDoesNotMatchRegularExpression('/"skipped":\s*[1-9]/', $output);
    }

    /**
     * @param  array<string, string>  $environment
     */
    private function runProbe(array $environment = [], string $probe = 'tests/Probes/RefreshDatabaseProbeTest.php'): Process
    {
        $process = new Process([PHP_BINARY, 'vendor/bin/phpunit', '--no-coverage', $probe], base_path(), $environment, timeout: 180);
        $process->run();

        return $process;
    }
}
