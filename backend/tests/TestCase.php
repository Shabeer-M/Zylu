<?php

namespace Tests;

use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use Tests\Support\TestingDatabaseGuard;

abstract class TestCase extends BaseTestCase
{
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
}
