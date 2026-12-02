<?php

declare(strict_types=1);

namespace App\Domain\Department\Entities;

use App\Domain\Department\Exceptions\InvalidDepartment;
use App\Domain\Shared\Time\UtcTimestamp;
use DateTimeImmutable;

/**
 * A department (DATABASE_DESIGN §2.1). Immutable; id and timestamps are null until persisted.
 */
final class Department
{
    public function __construct(
        private readonly ?int $id,
        private readonly string $name,
        private readonly ?string $description,
        private readonly ?DateTimeImmutable $createdAt = null,
        private readonly ?DateTimeImmutable $updatedAt = null,
    ) {
        if ($id !== null && $id < 1) {
            throw new InvalidDepartment(sprintf('The department id must be a positive integer, %d given.', $id));
        }

        if (trim($name) === '') {
            throw new InvalidDepartment('The department name must not be blank.');
        }

        UtcTimestamp::assert($createdAt, 'department created_at');
        UtcTimestamp::assert($updatedAt, 'department updated_at');
    }

    public function id(): ?int
    {
        return $this->id;
    }

    public function name(): string
    {
        return $this->name;
    }

    public function description(): ?string
    {
        return $this->description;
    }

    public function createdAt(): ?DateTimeImmutable
    {
        return $this->createdAt;
    }

    public function updatedAt(): ?DateTimeImmutable
    {
        return $this->updatedAt;
    }
}
