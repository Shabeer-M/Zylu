<?php

declare(strict_types=1);

namespace App\Http\Requests\Api\V1\Employees;

use App\Application\Employee\DTOs\EmployeeInput;
use App\Application\Shared\BusinessDate;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Shared\Time\CalendarDate;
use App\Http\Rules\JoiningDateNotInFuture;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * POST and PUT /api/v1/employees (API_SPECIFICATION §5.4–§5.5). PUT is a full replacement, so the
 * rules are identical; uniqueness ignores the employee being updated. Strings are trimmed by
 * Laravel's global middleware; email uniqueness is case-insensitive (collation) and the email is
 * stored lower-cased.
 */
final class SaveEmployeeRequest extends FormRequest
{
    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        $id = $this->route('employee');
        $ignore = is_numeric($id) ? (int) $id : null;

        return [
            'employee_code' => ['required', 'string', 'regex:/^[A-Z0-9-]{3,20}$/', Rule::unique('employees', 'employee_code')->ignore($ignore)],
            'first_name' => ['required', 'string', 'max:100'],
            'last_name' => ['required', 'string', 'max:100'],
            'email' => ['required', 'string', 'email:rfc', 'max:255', Rule::unique('employees', 'email')->ignore($ignore)],
            'phone' => ['nullable', 'string', 'max:20', 'regex:/^\+?[0-9 ()-]{7,20}$/'],
            'designation' => ['required', 'string', 'max:100'],
            'department_id' => ['required', 'integer', 'min:1', 'exists:departments,id'],
            'joining_date' => ['required', 'date_format:Y-m-d', 'after_or_equal:1950-01-01', new JoiningDateNotInFuture($this->container->make(BusinessDate::class))],
            'status' => ['required', Rule::enum(EmploymentStatus::class)],
        ];
    }

    public function toInput(): EmployeeInput
    {
        return new EmployeeInput(
            employeeCode: $this->string('employee_code')->toString(),
            firstName: $this->string('first_name')->toString(),
            lastName: $this->string('last_name')->toString(),
            email: mb_strtolower($this->string('email')->toString()),
            phone: $this->filled('phone') ? $this->string('phone')->toString() : null,
            designation: $this->string('designation')->toString(),
            departmentId: $this->integer('department_id'),
            joiningDate: CalendarDate::fromString($this->string('joining_date')->toString()),
            status: EmploymentStatus::from($this->string('status')->toString()),
        );
    }
}
