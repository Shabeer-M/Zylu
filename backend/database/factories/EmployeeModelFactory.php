<?php

namespace Database\Factories;

use App\Domain\Employee\Enums\EmploymentStatus;
use App\Infrastructure\Persistence\Models\DepartmentModel;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * Valid employees for tests and seeding. Joining dates fall between 12 years ago and yesterday,
 * so a generated date is never in the future (BR-10). Tests that depend on exact dates must set
 * them explicitly with joinedOn().
 *
 * @extends Factory<EmployeeModel>
 */
class EmployeeModelFactory extends Factory
{
    protected $model = EmployeeModel::class;

    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        $firstName = fake()->firstName();
        $lastName = fake()->lastName();

        return [
            'employee_code' => 'ZYL-'.fake()->unique()->numerify('#####'),
            'first_name' => mb_substr($firstName, 0, 100),
            'last_name' => mb_substr($lastName, 0, 100),
            'email' => strtolower(fake()->unique()->safeEmail()),
            'phone' => fake()->optional(0.7)->numerify('+91 98### #####'),
            'designation' => mb_substr(fake()->jobTitle(), 0, 100),
            'department_id' => DepartmentModel::factory(),
            'joining_date' => fake()->dateTimeBetween('-12 years', '-1 day')->format('Y-m-d'),
            'status' => fake()->boolean(80) ? EmploymentStatus::Active : EmploymentStatus::Inactive,
        ];
    }

    public function active(): self
    {
        return $this->state(['status' => EmploymentStatus::Active]);
    }

    public function inactive(): self
    {
        return $this->state(['status' => EmploymentStatus::Inactive]);
    }

    /**
     * @param  string  $date  date-only "Y-m-d"
     */
    public function joinedOn(string $date): self
    {
        return $this->state(['joining_date' => $date]);
    }

    public function forDepartment(DepartmentModel $department): self
    {
        return $this->state(['department_id' => $department->id]);
    }
}
