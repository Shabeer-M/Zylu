<?php

declare(strict_types=1);

namespace App\Infrastructure\Persistence\Mappers;

use App\Domain\Department\Entities\Department;
use App\Domain\Department\ValueObjects\DepartmentSummary;
use App\Infrastructure\Persistence\Models\DepartmentModel;
use LogicException;

final class DepartmentMapper
{
    public function toEntity(DepartmentModel $model): Department
    {
        return new Department(
            id: $model->id,
            name: $model->name,
            description: $model->description,
            createdAt: Timestamps::toUtc($model->created_at),
            updatedAt: Timestamps::toUtc($model->updated_at),
        );
    }

    /** Requires the model to be loaded with withCount('employees'). */
    public function toSummary(DepartmentModel $model): DepartmentSummary
    {
        if ($model->employees_count === null) {
            throw new LogicException('Department summaries need withCount(\'employees\').');
        }

        return new DepartmentSummary($this->toEntity($model), (int) $model->employees_count);
    }

    /**
     * @return array{name: string, description: string|null}
     */
    public function toAttributes(Department $department): array
    {
        return [
            'name' => $department->name(),
            'description' => $department->description(),
        ];
    }
}
