<?php

namespace Tests\Feature\Database;

use Database\Seeders\DatabaseSeeder;
use Illuminate\Support\Facades\DB;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * PR #1 review, finding M4: the general seeder must be safe to run and must never
 * create a predictable login such as test@example.com / "password".
 *
 * Uses the guarded zylu_ems_testing schema and needs DB_PASSWORD exported in the shell;
 * without it the test is skipped with that reason rather than silently passing.
 */
class DatabaseSeederTest extends TestCase
{
    #[Test]
    public function the_general_seeder_creates_no_user_accounts(): void
    {
        $this->requireTestingDatabaseCredentials();

        DB::beginTransaction();

        try {
            $usersBefore = DB::table('users')->count();

            $this->seed(DatabaseSeeder::class);

            $this->assertSame($usersBefore, DB::table('users')->count(), 'DatabaseSeeder must not create user accounts.');
            $this->assertFalse(DB::table('users')->where('email', 'test@example.com')->exists());
        } finally {
            DB::rollBack();
        }
    }

    #[Test]
    public function the_general_seeder_source_contains_no_user_factory_or_default_credentials(): void
    {
        $source = (string) file_get_contents(base_path('database/seeders/DatabaseSeeder.php'));

        $this->assertStringNotContainsString('User::factory', $source);
        $this->assertStringNotContainsString("'email' =>", $source);
    }
}
