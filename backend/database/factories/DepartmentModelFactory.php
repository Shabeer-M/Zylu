<?php

namespace Database\Factories;

use App\Infrastructure\Persistence\Models\DepartmentModel;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<DepartmentModel>
 */
class DepartmentModelFactory extends Factory
{
    protected $model = DepartmentModel::class;

    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'name' => mb_substr(ucwords(fake()->unique()->words(2, true)).' '.fake()->unique()->numberBetween(1, 99_999), 0, 100),
            'description' => fake()->optional(0.8)->sentence(),
        ];
    }
}
