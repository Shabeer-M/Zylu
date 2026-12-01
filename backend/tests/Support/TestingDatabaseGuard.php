<?php

namespace Tests\Support;

use Illuminate\Contracts\Config\Repository;
use Illuminate\Contracts\Foundation\Application;
use RuntimeException;

/**
 * Refuses to let the test suite run against anything but the dedicated MySQL test schema
 * (PR #1 review, finding M1; docs/DATABASE_DESIGN.md §8).
 *
 * Checked in Tests\TestCase::setUpTraits(), i.e. after the application boots but before
 * RefreshDatabase / DatabaseMigrations / DatabaseTruncation / DatabaseTransactions run,
 * so an unsafe configuration fails before any database statement is issued.
 * The guard inspects configuration only; it never opens a connection.
 */
final class TestingDatabaseGuard
{
    public const CONNECTION = 'mysql';

    public const DATABASE = 'zylu_ems_testing';

    public static function assertSafe(Application $app): void
    {
        /** @var Repository $config */
        $config = $app->make('config');
        $default = (string) $config->get('database.default');

        $violations = self::violations(
            defaultConnection: $default,
            driver: self::stringOrNull($config->get("database.connections.{$default}.driver")),
            database: self::stringOrNull($config->get("database.connections.{$default}.database")),
            configurationCached: $app->configurationIsCached(),
        );

        if ($violations !== []) {
            throw new RuntimeException(
                'Refusing to run tests against an unsafe database configuration: '.implode(' ', $violations)
            );
        }
    }

    /**
     * Pure rule evaluation, unit-testable without a framework.
     *
     * @return list<string> human-readable reasons; empty when safe
     */
    public static function violations(string $defaultConnection, ?string $driver, ?string $database, bool $configurationCached): array
    {
        $violations = [];

        if ($configurationCached) {
            $violations[] = 'Laravel configuration is cached (bootstrap/cache/config.php), so .env.testing and phpunit.xml are ignored; run `php artisan config:clear`.';
        }

        if ($defaultConnection !== self::CONNECTION || $driver !== self::CONNECTION) {
            $violations[] = sprintf('The default connection must be "%s" with driver "%s" (got "%s" / "%s").', self::CONNECTION, self::CONNECTION, $defaultConnection, $driver ?? 'null');
        }

        if ($database !== self::DATABASE) {
            $violations[] = sprintf('The database must be exactly "%s" (got "%s").', self::DATABASE, $database ?? 'null');
        }

        return $violations;
    }

    private static function stringOrNull(mixed $value): ?string
    {
        return is_string($value) ? $value : null;
    }
}
