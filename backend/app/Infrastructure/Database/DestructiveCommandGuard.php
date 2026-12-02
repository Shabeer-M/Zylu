<?php

declare(strict_types=1);

namespace App\Infrastructure\Database;

use Illuminate\Console\Events\CommandStarting;
use Illuminate\Contracts\Config\Repository;
use Illuminate\Contracts\Console\Kernel as ConsoleKernel;
use Illuminate\Contracts\Events\Dispatcher;
use Illuminate\Foundation\Console\Kernel as FoundationConsoleKernel;
use Illuminate\Support\Arr;
use Illuminate\Support\ConfigurationUrlParser;
use Illuminate\Support\Facades\DB;
use Symfony\Component\Console\Input\InputInterface;

/**
 * Destructive Artisan commands (migrate:fresh, migrate:refresh, migrate:reset, migrate:rollback,
 * db:wipe) may only run against MySQL `zylu_ems_testing` (M3 decision D4; PR #3 review).
 *
 * The decision uses the EFFECTIVE target of the connection the command will actually use:
 * - the connection named by --database (as bound by Symfony before CommandStarting fires, so a
 *   repeated option resolves exactly as the command reads it), otherwise `database.default`;
 *   it is looked up exactly as DatabaseManager does, and an unknown, empty or suffixed
 *   (`::write`) name is refused;
 * - DB_URL merged into that connection's config exactly as Laravel does when connecting;
 * - a single write endpoint: read/write splits (`read`, `write`), pooled `direct` endpoints and
 *   endpoint lists (`host`, `port` or `unix_socket` arrays) are refused outright, because each can
 *   send writes somewhere other than the base host and database.
 * It is re-evaluated whenever a command starts (including under APP_ENV=testing, see register()),
 * and no connection is opened to decide. Refused
 * commands print Laravel's "prohibited" warning and exit with failure.
 */
final class DestructiveCommandGuard
{
    public const ALLOWED_DRIVER = 'mysql';

    public const ALLOWED_DATABASE = 'zylu_ems_testing';

    /** Keys that add endpoints which may receive writes in addition to the base configuration. */
    private const ENDPOINT_OVERRIDES = ['read', 'write', 'direct'];

    /** Keys that, given as arrays, make Laravel try several endpoints in turn. */
    private const ENDPOINT_KEYS = ['host', 'port', 'unix_socket'];

    public static function register(Repository $config, Dispatcher $events, ConsoleKernel $kernel): void
    {
        self::apply($config, null);

        // Laravel only reroutes Symfony's console events to CommandStarting when APP_ENV is not
        // `testing`, yet `--env=testing` is exactly where destructive commands are allowed. Turn the
        // rerouting on for every console run so --database is always seen (idempotent).
        if ($kernel instanceof FoundationConsoleKernel) {
            $kernel->rerouteSymfonyCommandEvents();
        }

        $events->listen(CommandStarting::class, static function (CommandStarting $event) use ($config): void {
            self::apply($config, self::selectedConnection($event->input));
        });
    }

    /**
     * @param  array<string, mixed>  $connection  a `database.connections.*` entry
     */
    public static function allows(array $connection): bool
    {
        $effective = (new ConfigurationUrlParser)->parseConfiguration($connection);

        foreach (self::ENDPOINT_OVERRIDES as $key) {
            if (array_key_exists($key, $effective)) {
                return false;
            }
        }

        foreach (self::ENDPOINT_KEYS as $key) {
            if (is_array($effective[$key] ?? null)) {
                return false;
            }
        }

        return ($effective['driver'] ?? null) === self::ALLOWED_DRIVER
            && ($effective['database'] ?? null) === self::ALLOWED_DATABASE;
    }

    /**
     * Whether the connection a command selects is allowed. Null means no --database option was
     * given, so the default connection is used; any other non-string or empty value is refused.
     */
    public static function allowsSelection(Repository $config, mixed $selected): bool
    {
        $name = $selected ?? $config->get('database.default');

        if (! is_string($name) || $name === '') {
            return false;
        }

        // Same lookup as DatabaseManager::configuration(): dot notation into database.connections.
        $connection = Arr::get((array) $config->get('database.connections', []), $name);

        return is_array($connection) && self::allows($connection);
    }

    private static function selectedConnection(InputInterface $input): mixed
    {
        return $input->hasOption('database') ? $input->getOption('database') : null;
    }

    private static function apply(Repository $config, mixed $selected): void
    {
        DB::prohibitDestructiveCommands(! self::allowsSelection($config, $selected));
    }
}
