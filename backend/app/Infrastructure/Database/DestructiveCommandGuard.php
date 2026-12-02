<?php

declare(strict_types=1);

namespace App\Infrastructure\Database;

use Illuminate\Console\Events\CommandStarting;
use Illuminate\Contracts\Config\Repository;
use Illuminate\Contracts\Events\Dispatcher;
use Illuminate\Support\ConfigurationUrlParser;
use Illuminate\Support\Facades\DB;

/**
 * Destructive Artisan commands (migrate:fresh, migrate:refresh, migrate:reset, migrate:rollback,
 * db:wipe) may only run against MySQL `zylu_ems_testing` (M3 decision D4; PR #3 review, Finding 1).
 *
 * The decision uses the EFFECTIVE target: DB_URL is merged into the connection config exactly as
 * Laravel does when connecting, so neither an inherited DB_DATABASE nor DB_URL can point a reset
 * at the development database. It is re-evaluated whenever a command starts, and no connection is
 * opened to decide. Refused commands print Laravel's "prohibited" warning and exit with failure.
 */
final class DestructiveCommandGuard
{
    public const ALLOWED_DRIVER = 'mysql';

    public const ALLOWED_DATABASE = 'zylu_ems_testing';

    public static function register(Repository $config, Dispatcher $events): void
    {
        self::apply($config);

        $events->listen(CommandStarting::class, static fn () => self::apply($config));
    }

    /**
     * @param  array<string, mixed>  $connection  a `database.connections.*` entry
     */
    public static function allows(array $connection): bool
    {
        $effective = (new ConfigurationUrlParser)->parseConfiguration($connection);

        return ($effective['driver'] ?? null) === self::ALLOWED_DRIVER
            && ($effective['database'] ?? null) === self::ALLOWED_DATABASE;
    }

    private static function apply(Repository $config): void
    {
        $default = $config->get('database.default');
        $connection = $config->get("database.connections.{$default}");

        DB::prohibitDestructiveCommands(! (is_array($connection) && self::allows($connection)));
    }
}
