<?php

namespace Tests\Feature\Database;

use App\Infrastructure\Database\DestructiveCommandGuard;
use Illuminate\Support\ConfigurationUrlParser;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Symfony\Component\Process\Process;
use Tests\TestCase;

/**
 * PR #3 review, Finding 1: destructive Artisan commands (migrate:fresh/refresh/reset/rollback,
 * db:wipe) only ever run against MySQL zylu_ems_testing, whatever DB_DATABASE or DB_URL a shell
 * exports. Subprocess checks target a database that does not exist, so a broken guard could
 * not damage anything; refusal happens before any connection is opened.
 *
 * Second review: the guard also judges every endpoint that could receive writes (read/write
 * splits, endpoint lists) and the connection a command actually selects with --database.
 * Cases naming zylu_ems point at a closed port (127.0.0.1:1), so even a broken guard could
 * never reach the development database.
 */
class DestructiveCommandGuardTest extends TestCase
{
    private const MISSING_DATABASE = 'zylu_ems_guard_probe_does_not_exist';

    private const GUARDED_COMMANDS = ['migrate:fresh', 'migrate:refresh', 'migrate:reset', 'migrate:rollback', 'db:wipe'];

    private const TESTING_URL = 'mysql://127.0.0.1:3306/zylu_ems_testing';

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
            'plain testing url with options' => [['driver' => 'mysql', 'url' => self::TESTING_URL.'?charset=utf8mb4&collation=utf8mb4_0900_ai_ci'], true],

            // Read/write splits: ConnectionFactory merges `write` over the base config for writes.
            'url write[database] override' => [['driver' => 'mysql', 'url' => self::TESTING_URL.'?read[host]=127.0.0.1&write[database]=zylu_ems'], false],
            'url write override without read' => [['driver' => 'mysql', 'url' => self::TESTING_URL.'?write[database]=zylu_ems'], false],
            'url read/write host override' => [['driver' => 'mysql', 'url' => self::TESTING_URL.'?read[host]=127.0.0.1&write[host]=10.0.0.9'], false],
            'config write.database override' => [['driver' => 'mysql', 'database' => 'zylu_ems_testing', 'read' => ['host' => ['127.0.0.1']], 'write' => ['database' => 'zylu_ems']], false],
            'config read/write hosts, same database' => [['driver' => 'mysql', 'database' => 'zylu_ems_testing', 'read' => ['host' => ['127.0.0.1']], 'write' => ['host' => ['10.0.0.9']]], false],
            'config list of write endpoints' => [['driver' => 'mysql', 'database' => 'zylu_ems_testing', 'read' => ['host' => '127.0.0.1'], 'write' => [['database' => 'zylu_ems_testing'], ['database' => 'zylu_ems']]], false],
            'pooled direct endpoint' => [['driver' => 'mysql', 'database' => 'zylu_ems_testing', 'direct' => ['database' => 'zylu_ems']], false],

            // Endpoint lists: Laravel tries each host in turn.
            'url host list' => [['driver' => 'mysql', 'url' => self::TESTING_URL.'?host[]=127.0.0.1&host[]=10.0.0.9'], false],
            'config host list' => [['driver' => 'mysql', 'database' => 'zylu_ems_testing', 'host' => ['127.0.0.1', '10.0.0.9']], false],
            'url query database overrides the path' => [['driver' => 'mysql', 'url' => self::TESTING_URL.'?database=zylu_ems'], false],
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

    #[Test]
    public function a_conflicting_write_override_really_redirects_writes_in_this_laravel_version(): void
    {
        // Precondition for the read/write cases: the installed framework honours the override.
        // ConnectionFactory::make() builds the PDO lazily, so nothing connects here.
        $effective = (new ConfigurationUrlParser)->parseConfiguration(
            ['driver' => 'mysql', 'url' => 'mysql://127.0.0.1:1/zylu_ems_testing?read[host]=127.0.0.1&write[database]=zylu_ems'],
        );

        $connection = $this->app->make('db.factory')->make($effective, 'guard_probe');

        $this->assertSame('zylu_ems', $connection->getDatabaseName(), 'Writes would target the write override.');
        $this->assertFalse(DestructiveCommandGuard::allows(['driver' => 'mysql', 'url' => 'mysql://127.0.0.1:1/zylu_ems_testing?read[host]=127.0.0.1&write[database]=zylu_ems']));
    }

    /**
     * @return array<string, array{0: list<string>, 1: array<string, string>}>
     */
    public static function hostileInvocations(): array
    {
        $missing = self::MISSING_DATABASE;

        $cases = [
            'migrate:fresh, inherited DB_DATABASE' => [['migrate:fresh', '--force'], ['DB_DATABASE' => $missing]],
            'migrate:fresh, inherited DB_URL' => [['migrate:fresh', '--force'], ['DB_URL' => "mysql://127.0.0.1:3306/{$missing}"]],
            'migrate:fresh --seed, both inherited' => [['migrate:fresh', '--seed', '--force'], ['DB_DATABASE' => $missing, 'DB_URL' => "mysql://127.0.0.1:3306/{$missing}"]],
            'migrate:refresh' => [['migrate:refresh', '--force'], ['DB_DATABASE' => $missing]],
            'migrate:reset' => [['migrate:reset', '--force'], ['DB_DATABASE' => $missing]],
            'migrate:rollback' => [['migrate:rollback', '--force'], ['DB_URL' => "mysql://127.0.0.1:3306/{$missing}"]],
            'db:wipe' => [['db:wipe', '--force'], ['DB_DATABASE' => $missing]],
            'migrate:fresh, url with a write[database] override' => [['migrate:fresh', '--force'], ['DB_URL' => 'mysql://127.0.0.1:1/zylu_ems_testing?read[host]=127.0.0.1&write[database]=zylu_ems']],
            'db:wipe, url host list' => [['db:wipe', '--force'], ['DB_URL' => 'mysql://127.0.0.1:1/zylu_ems_testing?host[]=127.0.0.1&host[]=10.0.0.9']],
        ];
        foreach (self::GUARDED_COMMANDS as $command) {
            $cases["{$command} --database=sqlite"] = [[$command, '--force', '--database=sqlite'], []];
            $cases["{$command} --database=unknown"] = [[$command, '--force', '--database=no_such_connection'], []];
            $cases["{$command} --database sqlite (separate value)"] = [[$command, '--force', '--database', 'sqlite'], []];
            $cases["{$command} repeated --database, last one unsafe"] = [[$command, '--force', '--database=mysql', '--database=sqlite'], []];
        }
        $cases['db:wipe --database=mysql::write (suffix syntax)'] = [['db:wipe', '--force', '--database=mysql::write'], []];
        $cases['db:wipe --database= (empty name)'] = [['db:wipe', '--force', '--database='], []];

        return $cases;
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
        $this->assertStringNotContainsString('Connection refused', $output, 'Refused before any connection was attempted.');
        $this->assertStringNotContainsString('not configured', $output, 'An unknown connection is refused by the guard itself.');
        $this->assertFileDoesNotExist(base_path('zylu_ems_testing'), 'No SQLite file was created from the inherited DB_DATABASE.');
    }

    /**
     * @return array<string, array{0: string}>
     */
    public static function guardedCommands(): array
    {
        return array_combine(self::GUARDED_COMMANDS, array_map(fn (string $c) => [$c], self::GUARDED_COMMANDS));
    }

    #[Test]
    #[DataProvider('guardedCommands')]
    public function database_option_selecting_a_development_mysql_connection_is_refused(string $command): void
    {
        // The default connection stays the safe testing schema; only --database points elsewhere.
        config(['database.connections.development_probe' => [
            'driver' => 'mysql', 'host' => '127.0.0.1', 'port' => 1, 'database' => 'zylu_ems',
            'username' => 'guard_probe', 'password' => '',
        ]]);

        $this->artisan($command, ['--database' => 'development_probe', '--force' => true])
            ->expectsOutputToContain('This command is prohibited from running in this environment.')
            ->assertFailed();
    }

    /**
     * @return array<string, array{0: list<string>}>
     */
    public static function safeSelections(): array
    {
        return [
            'no --database option (default testing connection)' => [[]],
            'explicit --database=mysql (the testing connection)' => [['--database=mysql']],
        ];
    }

    /**
     * @param  list<string>  $options
     */
    #[Test]
    #[DataProvider('safeSelections')]
    public function a_safe_testing_connection_is_still_allowed(array $options): void
    {
        $this->requireTestingDatabaseCredentials();

        // Additive `migrate` first, so the probe does not depend on what earlier tests left behind.
        $migrate = $this->artisanProcess(['migrate', '--force', '--env=testing'], []);
        $this->assertSame(0, $migrate->getExitCode(), $migrate->getOutput().$migrate->getErrorOutput());

        // --pretend lists the rollback SQL without executing it: the allowed path, with no changes.
        $process = $this->artisanProcess(['migrate:rollback', '--pretend', ...$options, '--env=testing'], []);
        $output = $process->getOutput().$process->getErrorOutput();

        $this->assertSame(0, $process->getExitCode(), $output);
        $this->assertStringNotContainsString('prohibited', $output);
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
