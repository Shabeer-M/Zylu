<?php

namespace Tests\Feature\Database;

use App\Infrastructure\Database\DestructiveCommandGuard;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Symfony\Component\Process\Process;
use Tests\TestCase;

/**
 * PR #3 review, Finding 1: destructive Artisan commands (migrate:fresh/refresh/reset/rollback,
 * db:wipe) only ever run against MySQL zylu_ems_testing, whatever DB_DATABASE or DB_URL a shell
 * exports. Subprocess checks target a database that does not exist, so a broken guard could
 * not damage anything; refusal happens before any connection is opened.
 */
class DestructiveCommandGuardTest extends TestCase
{
    private const MISSING_DATABASE = 'zylu_ems_guard_probe_does_not_exist';

    /**
     * @return array<string, array{0: array<string, mixed>, 1: bool}>
     */
    public static function targets(): array
    {
        return [
            'testing schema' => [['driver' => 'mysql', 'database' => 'zylu_ems_testing'], true],
            'development schema' => [['driver' => 'mysql', 'database' => 'zylu_ems'], false],
            'similar name' => [['driver' => 'mysql', 'database' => 'zylu_ems_testing_copy'], false],
            'url overrides a safe database' => [['driver' => 'mysql', 'database' => 'zylu_ems_testing', 'url' => 'mysql://127.0.0.1:3306/zylu_ems'], false],
            'url selects the testing schema' => [['driver' => 'mysql', 'database' => 'zylu_ems', 'url' => 'mysql://127.0.0.1:3306/zylu_ems_testing'], true],
            'other driver' => [['driver' => 'sqlite', 'database' => 'zylu_ems_testing'], false],
        ];
    }

    /**
     * @param  array<string, mixed>  $connection
     */
    #[Test]
    #[DataProvider('targets')]
    public function it_allows_only_the_effective_testing_schema(array $connection, bool $allowed): void
    {
        $this->assertSame($allowed, DestructiveCommandGuard::allows($connection));
    }

    /**
     * @return array<string, array{0: list<string>, 1: array<string, string>}>
     */
    public static function hostileInvocations(): array
    {
        $missing = self::MISSING_DATABASE;

        return [
            'migrate:fresh, inherited DB_DATABASE' => [['migrate:fresh', '--force'], ['DB_DATABASE' => $missing]],
            'migrate:fresh, inherited DB_URL' => [['migrate:fresh', '--force'], ['DB_URL' => "mysql://127.0.0.1:3306/{$missing}"]],
            'migrate:fresh --seed, both inherited' => [['migrate:fresh', '--seed', '--force'], ['DB_DATABASE' => $missing, 'DB_URL' => "mysql://127.0.0.1:3306/{$missing}"]],
            'migrate:refresh' => [['migrate:refresh', '--force'], ['DB_DATABASE' => $missing]],
            'migrate:reset' => [['migrate:reset', '--force'], ['DB_DATABASE' => $missing]],
            'migrate:rollback' => [['migrate:rollback', '--force'], ['DB_URL' => "mysql://127.0.0.1:3306/{$missing}"]],
            'db:wipe' => [['db:wipe', '--force'], ['DB_DATABASE' => $missing]],
        ];
    }

    /**
     * @param  list<string>  $command
     * @param  array<string, string>  $environment
     */
    #[Test]
    #[DataProvider('hostileInvocations')]
    public function destructive_commands_refuse_any_other_effective_database(array $command, array $environment): void
    {
        $process = $this->artisanProcess([...$command, '--env=testing'], $environment);
        $output = $process->getOutput().$process->getErrorOutput();

        $this->assertNotSame(0, $process->getExitCode(), $output);
        $this->assertStringContainsString('This command is prohibited from running in this environment.', $output);
        $this->assertStringNotContainsString('Dropping all tables', $output);
        $this->assertStringNotContainsString('Unknown database', $output, 'Refused before any connection was made.');
    }

    #[Test]
    public function the_documented_reset_pins_the_testing_schema_despite_hostile_variables(): void
    {
        // The README/DATABASE_DESIGN command, minus the destructive part: resolve its effective target.
        $process = new Process(
            ['env', '-u', 'DB_URL', 'DB_CONNECTION=mysql', 'DB_DATABASE=zylu_ems_testing', PHP_BINARY, 'artisan', 'tinker', '--env=testing',
                '--execute=echo Illuminate\\Support\\Facades\\DB::connection()->getDatabaseName();'],
            base_path(),
            ['DB_DATABASE' => 'zylu_ems', 'DB_URL' => 'mysql://127.0.0.1:3306/zylu_ems', 'DB_CONNECTION' => 'sqlite'],
            timeout: 120,
        );
        $process->run();

        $this->assertSame(0, $process->getExitCode(), $process->getErrorOutput());
        $this->assertSame('zylu_ems_testing', trim($process->getOutput()));
    }

    /**
     * @param  list<string>  $arguments
     * @param  array<string, string>  $environment
     */
    private function artisanProcess(array $arguments, array $environment): Process
    {
        $process = new Process([PHP_BINARY, 'artisan', ...$arguments, '--no-interaction'], base_path(), $environment, timeout: 120);
        $process->run();

        return $process;
    }
}
