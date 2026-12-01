<?php

namespace Database\Seeders;

use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    use WithoutModelEvents;

    /**
     * Seed the application's database.
     *
     * Intentionally creates no users. The skeleton's default `test@example.com`
     * account (factory password "password") was removed because it would become a
     * predictable login once authentication exists (PR #1 review, finding M4;
     * docs/SECURITY_DESIGN.md §4).
     *
     * The administrator account will come from an environment-driven
     * AdminUserSeeder (SEED_ADMIN_NAME / SEED_ADMIN_EMAIL / SEED_ADMIN_PASSWORD) that
     * refuses weak or default passwords in production. Departments, employees and
     * boundary data follow in M3 (docs/DATABASE_DESIGN.md §7).
     */
    public function run(): void
    {
        //
    }
}
