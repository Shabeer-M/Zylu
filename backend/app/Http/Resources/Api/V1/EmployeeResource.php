<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Application\Employee\DTOs\LongServiceStatus;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * API_SPECIFICATION §5.1. `years_of_service` and `is_highlighted` are computed by the backend for
 * the request's business date (meta.as_of); clients must not recalculate them.
 *
 * @property LongServiceStatus $resource
 */
final class EmployeeResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $employee = $this->resource->employee;

        return [
            'id' => $employee->id(),
            'employee_code' => $employee->employeeCode(),
            'first_name' => $employee->firstName(),
            'last_name' => $employee->lastName(),
            'full_name' => $employee->fullName(),
            'email' => $employee->email(),
            'phone' => $employee->phone(),
            'designation' => $employee->designation(),
            'department' => ['id' => $employee->department()->id, 'name' => $employee->department()->name],
            'joining_date' => $employee->joiningDate()->toString(),
            'status' => $employee->status()->value,
            'years_of_service' => $this->resource->yearsOfService,
            'is_highlighted' => $this->resource->isHighlighted,
            'created_at' => Timestamps::format($employee->createdAt()),
            'updated_at' => Timestamps::format($employee->updatedAt()),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public function with(Request $request): array
    {
        return ['meta' => ['as_of' => $this->resource->asOf->toString()]];
    }
}
