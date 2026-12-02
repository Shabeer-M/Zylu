<?php

namespace Database\Seeders;

use App\Infrastructure\Persistence\Models\DepartmentModel;
use Illuminate\Database\Seeder;

/** The eight demo departments (DATABASE_DESIGN §7). Idempotent: matched by name. */
class DepartmentSeeder extends Seeder
{
    public const DEPARTMENTS = [
        'Engineering' => 'Product engineering and platform teams.',
        'Product' => 'Product management and discovery.',
        'Design' => 'User experience, interface and brand design.',
        'Sales' => 'New business and account growth.',
        'Marketing' => 'Brand, content and demand generation.',
        'Human Resources' => 'People operations, hiring and employee experience.',
        'Finance' => 'Accounting, payroll and financial planning.',
        'Operations' => 'Facilities, IT support and business operations.',
    ];

    public function run(): void
    {
        foreach (self::DEPARTMENTS as $name => $description) {
            DepartmentModel::query()->updateOrCreate(['name' => $name], ['description' => $description]);
        }
    }
}
