<?php

namespace Tests\Feature\Database;

use Illuminate\Support\Facades\Schema;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * The M3 migrations are reversible (DATABASE_DESIGN §5): down then up again on zylu_ems_testing.
 * Deliberately not RefreshDatabase: DDL commits implicitly in MySQL, so this test manages the
 * schema itself and always leaves it fully migrated for the rest of the suite.
 */
class PersistenceMigrationRoundTripTest extends TestCase
{
    #[Test]
    public function the_department_and_employee_migrations_roll_back_and_reapply(): void
    {
        $this->requireTestingDatabaseCredentials();

        $this->artisan('migrate', ['--force' => true])->assertSuccessful();
        $this->assertTrue(Schema::hasTable('departments'));
        $this->assertTrue(Schema::hasTable('employees'));

        try {
            $this->artisan('migrate:rollback', ['--step' => 2, '--force' => true])->assertSuccessful();

            $this->assertFalse(Schema::hasTable('employees'), 'employees is dropped first (it references departments).');
            $this->assertFalse(Schema::hasTable('departments'));
            $this->assertTrue(Schema::hasTable('users'), 'Earlier migrations are untouched.');
        } finally {
            $this->artisan('migrate', ['--force' => true])->assertSuccessful();
        }

        $this->assertTrue(Schema::hasTable('departments'));
        $this->assertTrue(Schema::hasTable('employees'));
        $this->assertSame(['department_id'], Schema::getForeignKeys('employees')[0]['columns']);
    }
}
