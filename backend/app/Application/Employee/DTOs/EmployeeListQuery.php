<?php

declare(strict_types=1);

namespace App\Application\Employee\DTOs;

use App\Domain\Employee\Enums\EmployeeSort;
use App\Domain\Employee\Enums\EmploymentStatus;

/** GET /employees filters (API_SPECIFICATION §5.2). `highlighted` null means "no highlight filter". */
final readonly class EmployeeListQuery
{
    public function __construct(
        public ?string $search = null,
        public ?EmploymentStatus $status = null,
        public ?int $departmentId = null,
        public ?bool $highlighted = null,
        public EmployeeSort $sort = EmployeeSort::Name,
    ) {}
}
