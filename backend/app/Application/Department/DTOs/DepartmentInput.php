<?php

declare(strict_types=1);

namespace App\Application\Department\DTOs;

/** Validated department fields for create and full-replacement update (API_SPECIFICATION §6.4–§6.5). */
final readonly class DepartmentInput
{
    public function __construct(
        public string $name,
        public ?string $description,
    ) {}
}
