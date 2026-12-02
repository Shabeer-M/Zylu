<?php

namespace Database\Seeders;

use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    use WithoutModelEvents;

    /**
     * Seed the application's database (DATABASE_DESIGN §7).
     *
     * The administrator comes only from SEED_ADMIN_* (AdminUserSeeder): there is no default
     * test@example.com / "password" account (PR #1 review finding M4). Destructive commands such
     * as `migrate:fresh --seed` are only ever run against zylu_ems_testing (M3 decision D4).
     */
    public function run(): void
    {
        $this->call([
            AdminUserSeeder::class,
            DepartmentSeeder::class,
            EmployeeSeeder::class,
            BoundaryEmployeeSeeder::class,
        ]);
    }
}
