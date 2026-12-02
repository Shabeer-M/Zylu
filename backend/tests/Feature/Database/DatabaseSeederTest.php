<?php

namespace Tests\Feature\Database;

use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * PR #1 review, finding M4: the general seeder must be safe to run and must never
 * create a predictable login such as test@example.com / "password".
 *
 * Runs on the guarded zylu_ems_testing schema (RefreshDatabase); skipped with a reason when
 * DB_PASSWORD is not exported (M3 decision D5).
 */
class DatabaseSeederTest extends TestCase
{
    use RefreshDatabase;

    #[Test]
    public function the_general_seeder_creates_no_user_accounts_without_admin_configuration(): void
    {
        config(['seeding.admin.email' => null, 'seeding.admin.password' => null]);

        $this->seed(DatabaseSeeder::class);

        $this->assertSame(0, DB::table('users')->count(), 'DatabaseSeeder must not create user accounts on its own.');
        $this->assertFalse(DB::table('users')->where('email', 'test@example.com')->exists());
    }

    #[Test]
    public function the_general_seeder_source_contains_no_user_factory_or_default_credentials(): void
    {
        $source = (string) file_get_contents(base_path('database/seeders/DatabaseSeeder.php'));

        $this->assertStringNotContainsString('User::factory', $source);
        $this->assertStringNotContainsString("'email' =>", $source);
    }
}
