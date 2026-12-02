<?php

namespace Tests;

use Illuminate\Foundation\Testing\DatabaseMigrations;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Foundation\Testing\DatabaseTruncation;
use Illuminate\Foundation\Testing\LazilyRefreshDatabase;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use Tests\Support\TestingDatabaseGuard;

abstract class TestCase extends BaseTestCase
{
    /** Laravel testing traits that migrate, truncate or open transactions on the database. */
    private const DATABASE_TRAITS = [
        RefreshDatabase::class,
        LazilyRefreshDatabase::class,
        DatabaseMigrations::class,
        DatabaseTruncation::class,
        DatabaseTransactions::class,
    ];

    /**
     * Laravel boots the database testing traits (RefreshDatabase, DatabaseMigrations,
     * DatabaseTruncation, DatabaseTransactions) here, after the application exists.
     * The guard runs first, so an unsafe database configuration aborts the test before
     * any migration, truncation or transaction touches a database.
     *
     * @return array<class-string, class-string>
     */
    protected function setUpTraits()
    {
        TestingDatabaseGuard::assertSafe($this->app);

        // M3 decision D5: after the guard (never instead of it), a database-trait test without
        // DB_PASSWORD is skipped with a reason rather than erroring with "access denied".
        if ($this->usesDatabaseTraits()) {
            $this->requireTestingDatabaseCredentials();
        }

        return parent::setUpTraits();
    }

    /**
     * Tests that really connect to zylu_ems_testing need DB_PASSWORD exported in the shell
     * (it is deliberately absent from the committed .env.testing). Skip with an explicit
     * reason rather than failing on "access denied" or silently passing.
     */
    protected function requireTestingDatabaseCredentials(): void
    {
        if ((string) config('database.connections.mysql.password') === '') {
            $this->markTestSkipped('Requires DB_PASSWORD exported in the shell for the zylu_ems_testing database (see README §8).');
        }
    }

    private function usesDatabaseTraits(): bool
    {
        return array_intersect(self::DATABASE_TRAITS, class_uses_recursive(static::class)) !== [];
    }
}
