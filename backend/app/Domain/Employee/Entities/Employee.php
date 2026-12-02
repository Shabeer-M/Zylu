<?php

declare(strict_types=1);

namespace App\Domain\Employee\Entities;

use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Employee\Exceptions\InvalidEmployee;
use App\Domain\Employee\ValueObjects\DepartmentRef;
use App\Domain\Shared\Time\CalendarDate;
use App\Domain\Shared\Time\UtcTimestamp;
use DateTimeImmutable;

/**
 * An employee as the domain sees it (ARCHITECTURE §3.3). Immutable; id and timestamps are null
 * until persisted. Timestamps are UTC (M3 decision D2).
 *
 * It deliberately has no years-of-service or highlight fields: those are derived per request
 * from the joining date, status and business date by LongServiceHighlightPolicy (BR-7).
 */
final class Employee
{
    public function __construct(
        private readonly ?int $id,
        private readonly string $employeeCode,
        private readonly string $firstName,
        private readonly string $lastName,
        private readonly string $email,
        private readonly ?string $phone,
        private readonly string $designation,
        private readonly DepartmentRef $department,
        private readonly CalendarDate $joiningDate,
        private readonly EmploymentStatus $status,
        private readonly ?DateTimeImmutable $createdAt = null,
        private readonly ?DateTimeImmutable $updatedAt = null,
    ) {
        if ($id !== null && $id < 1) {
            throw InvalidEmployee::nonPositiveId('employee id', $id);
        }

        foreach (['employee code' => $employeeCode, 'first name' => $firstName, 'last name' => $lastName, 'designation' => $designation] as $attribute => $value) {
            if (trim($value) === '') {
                throw InvalidEmployee::blank($attribute);
            }
        }

        if (! str_contains($email, '@') || trim($email) !== $email) {
            throw InvalidEmployee::invalidEmail($email);
        }

        if ($phone !== null && trim($phone) === '') {
            throw InvalidEmployee::blank('phone (use null for no phone)');
        }

        UtcTimestamp::assert($createdAt, 'employee created_at');
        UtcTimestamp::assert($updatedAt, 'employee updated_at');
    }

    /** Null until the employee has been persisted. */
    public function id(): ?int
    {
        return $this->id;
    }

    public function employeeCode(): string
    {
        return $this->employeeCode;
    }

    public function firstName(): string
    {
        return $this->firstName;
    }

    public function lastName(): string
    {
        return $this->lastName;
    }

    public function fullName(): string
    {
        return $this->firstName.' '.$this->lastName;
    }

    public function email(): string
    {
        return $this->email;
    }

    public function phone(): ?string
    {
        return $this->phone;
    }

    public function designation(): string
    {
        return $this->designation;
    }

    public function department(): DepartmentRef
    {
        return $this->department;
    }

    public function joiningDate(): CalendarDate
    {
        return $this->joiningDate;
    }

    public function status(): EmploymentStatus
    {
        return $this->status;
    }

    public function isActive(): bool
    {
        return $this->status === EmploymentStatus::Active;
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
