<?php

namespace Tests\Feature\Database;

use PHPUnit\Framework\AssertionFailedError;
use PHPUnit\Framework\Attributes\Test;
use RuntimeException;
use SimpleXMLElement;
use Symfony\Component\Process\Process;
use Tests\TestCase;

/**
 * M3 decision D5: database-trait tests (RefreshDatabase etc.) are skipped with a reason when
 * DB_PASSWORD is not exported, instead of erroring with "access denied" before the test body
 * runs. The TestingDatabaseGuard still runs first and is not weakened.
 *
 * PR #3 review, Finding 5: probe outcomes are read from the child's JUnit XML report (structured
 * counts), never from its console summary, whose wording and format vary with the printer.
 */
class DatabaseCredentialsSkipTest extends TestCase
{
    private const PROBE = 'tests/Probes/RefreshDatabaseProbeTest.php';

    /** The probe's two assertions: a row was selected, and it names zylu_ems_testing. */
    private const PROBE_ASSERTIONS = 2;

    #[Test]
    public function a_refresh_database_test_is_skipped_without_db_password(): void
    {
        [$process, $report] = $this->runProbe(['DB_PASSWORD' => '']);
        $output = $process->getOutput().$process->getErrorOutput();

        $this->assertSame(0, $process->getExitCode(), "A skip must not fail the run:\n".$output);
        $this->assertSame(['tests' => 1, 'assertions' => 0, 'errors' => 0, 'failures' => 0, 'skipped' => 1], $report, $output);
        $this->assertStringNotContainsString('Access denied', $output);
    }

    #[Test]
    public function the_safety_guard_still_runs_before_the_credentials_skip(): void
    {
        // An unsafe database must still be REFUSED (failure), not merely skipped, even without a password.
        [$process] = $this->runProbe(['DB_PASSWORD' => ''], 'tests/Probes/UnsafeConfigurationProbeTest.php');
        $output = $process->getOutput().$process->getErrorOutput();

        $this->assertNotSame(0, $process->getExitCode(), $output);
        $this->assertStringContainsString('Refusing to run tests against an unsafe database configuration', $output);
    }

    #[Test]
    public function a_refresh_database_test_runs_against_the_testing_schema_with_db_password(): void
    {
        $this->requireTestingDatabaseCredentials();

        [$process, $report] = $this->runProbe();

        $this->assertProbeRanCompletely($process, $report);
    }

    #[Test]
    public function the_completion_check_rejects_a_probe_that_skipped(): void
    {
        // A skipped child exits 0; the structured check must still fail it.
        [$process, $report] = $this->runProbe(['DB_PASSWORD' => '']);

        $this->assertSame(0, $process->getExitCode());
        $this->expectException(AssertionFailedError::class);

        $this->assertProbeRanCompletely($process, $report);
    }

    /**
     * @param  array<string, int>  $report
     */
    private function assertProbeRanCompletely(Process $process, array $report): void
    {
        $output = $process->getOutput().$process->getErrorOutput();

        $this->assertSame(0, $process->getExitCode(), $output);
        $this->assertSame(
            ['tests' => 1, 'assertions' => self::PROBE_ASSERTIONS, 'errors' => 0, 'failures' => 0, 'skipped' => 0],
            $report,
            "The probe must run, skip nothing and complete both assertions:\n".$output,
        );
    }

    /**
     * Runs a probe in a PHPUnit subprocess and returns the process with the counts from its JUnit report.
     *
     * @param  array<string, string>  $environment
     * @return array{0: Process, 1: array<string, int>}
     */
    private function runProbe(array $environment = [], string $probe = self::PROBE): array
    {
        $junit = tempnam(sys_get_temp_dir(), 'zylu-probe-junit-');
        if ($junit === false) {
            throw new RuntimeException('Could not create a temporary JUnit report file.');
        }

        try {
            $process = new Process([PHP_BINARY, 'vendor/bin/phpunit', '--no-coverage', '--log-junit', $junit, $probe], base_path(), $environment, timeout: 180);
            $process->run();

            return [$process, $this->junitCounts((string) file_get_contents($junit))];
        } finally {
            @unlink($junit);
        }
    }

    /**
     * @return array<string, int>
     */
    private function junitCounts(string $xml): array
    {
        if (trim($xml) === '') {
            return [];
        }

        $suite = (new SimpleXMLElement($xml))->testsuite;
        $counts = [];
        foreach (['tests', 'assertions', 'errors', 'failures', 'skipped'] as $attribute) {
            $counts[$attribute] = (int) $suite[$attribute];
        }

        return $counts;
    }
}
