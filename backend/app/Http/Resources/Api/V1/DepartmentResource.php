<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Domain\Department\ValueObjects\DepartmentSummary;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * API_SPECIFICATION §6.1.
 *
 * @property DepartmentSummary $resource
 */
final class DepartmentResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $department = $this->resource->department;

        return [
            'id' => $department->id(),
            'name' => $department->name(),
            'description' => $department->description(),
            'employees_count' => $this->resource->employeesCount,
            'created_at' => Timestamps::format($department->createdAt()),
            'updated_at' => Timestamps::format($department->updatedAt()),
        ];
    }
}
