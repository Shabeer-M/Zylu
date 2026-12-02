<?php

namespace Database\Seeders;

use App\Application\Shared\BusinessDate;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Infrastructure\Persistence\Models\DepartmentModel;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use DateTimeImmutable;
use DateTimeZone;
use Faker\Factory as FakerFactory;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;
use RuntimeException;

/**
 * Sixty realistic demo employees (DATABASE_DESIGN §7). Deterministic (a locally seeded Faker, so
 * global test fakers are untouched) and idempotent (codes ZYL-0001..ZYL-0060, matched by code).
 * Exactly 80% are active; joining dates fall within the 12 years before the business date.
 */
class EmployeeSeeder extends Seeder
{
    public const COUNT = 60;

    private const FAKER_SEED = 20261202;

    private const MAX_SERVICE_DAYS = 12 * 365;

    private const DESIGNATIONS = [
        'Software Engineer', 'Senior Engineer', 'Product Manager', 'Designer', 'Account Executive',
        'Marketing Specialist', 'HR Partner', 'Accountant', 'Operations Analyst', 'Team Lead',
    ];

    public function run(BusinessDate $businessDate): void
    {
        $departmentIds = DepartmentModel::query()->orderBy('name')->pluck('id')->all();

        if ($departmentIds === []) {
            throw new RuntimeException('Seed departments first (DepartmentSeeder).');
        }

        $faker = FakerFactory::create('en_US');
        $faker->seed(self::FAKER_SEED);
        $today = new DateTimeImmutable($businessDate->today()->toString(), new DateTimeZone('UTC'));

        for ($number = 1; $number <= self::COUNT; $number++) {
            $code = sprintf('ZYL-%04d', $number);
            $firstName = $faker->firstName();
            $lastName = $faker->lastName();

            EmployeeModel::query()->updateOrCreate(['employee_code' => $code], [
                'first_name' => $firstName,
                'last_name' => $lastName,
                'email' => sprintf('%s.%s.%04d@example.com', Str::slug($firstName), Str::slug($lastName), $number),
                'phone' => $number % 3 === 0 ? null : $faker->numerify('+91 98### #####'),
                'designation' => self::DESIGNATIONS[$number % count(self::DESIGNATIONS)],
                'department_id' => $departmentIds[$number % count($departmentIds)],
                'joining_date' => $today->modify(sprintf('-%d days', $faker->numberBetween(0, self::MAX_SERVICE_DAYS)))->format('Y-m-d'),
                'status' => $number % 5 === 0 ? EmploymentStatus::Inactive : EmploymentStatus::Active,
            ]);
        }
    }
}
