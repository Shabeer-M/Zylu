<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Application\Dashboard\DTOs\DashboardSummary;
use App\Application\Employee\DTOs\LongServiceStatus;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * GET /dashboard/summary (API_SPECIFICATION §10).
 *
 * @property DashboardSummary $resource
 */
final class DashboardSummaryResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'employees' => [
                'total' => $this->resource->totalEmployees,
                'active' => $this->resource->activeEmployees,
                'inactive' => $this->resource->inactiveEmployees,
                'long_service' => $this->resource->longServiceEmployees,
            ],
            'departments' => [
                'total' => $this->resource->totalDepartments,
            ],
            'recent_employees' => array_map(
                fn (LongServiceStatus $status): array => (new EmployeeResource($status))->toArray($request),
                $this->resource->recentEmployees,
            ),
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
