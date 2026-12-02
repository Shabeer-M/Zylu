<?php

declare(strict_types=1);

namespace App\Application\Employee\DTOs;

use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Shared\Time\CalendarDate;

/** Validated fields for create and full-replacement update (API_SPECIFICATION §5.4–§5.5). */
final readonly class EmployeeInput
{
    public function __construct(
        public string $employeeCode,
        public string $firstName,
        public string $lastName,
        public string $email,
        public ?string $phone,
        public string $designation,
        public int $departmentId,
        public CalendarDate $joiningDate,
        public EmploymentStatus $status,
    ) {}
}
