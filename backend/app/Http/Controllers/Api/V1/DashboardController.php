<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Application\Dashboard\UseCases\GetDashboardSummary;
use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\DashboardSummaryResource;

/** API_SPECIFICATION §10. */
final class DashboardController extends Controller
{
    public function summary(GetDashboardSummary $summary): DashboardSummaryResource
    {
        return new DashboardSummaryResource($summary->execute());
    }
}
