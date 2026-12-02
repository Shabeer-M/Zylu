<?php

declare(strict_types=1);

namespace App\Http\Requests\Api\V1\Employees;

use App\Application\Employee\DTOs\EmployeeListQuery;
use App\Domain\Employee\Enums\EmployeeSort;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Shared\Pagination\PageRequest;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/** GET /api/v1/employees (API_SPECIFICATION §5.2). */
final class ListEmployeesRequest extends FormRequest
{
    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'page' => ['sometimes', 'integer', 'min:1', 'max:1000000'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:100'],
            'search' => ['sometimes', 'nullable', 'string', 'max:100'],
            'status' => ['sometimes', Rule::enum(EmploymentStatus::class)],
            'department_id' => ['sometimes', 'integer', 'min:1', 'exists:departments,id'],
            'highlighted' => ['sometimes', Rule::in(['true', 'false', '1', '0'])],
            'sort' => ['sometimes', Rule::enum(EmployeeSort::class)],
        ];
    }

    public function toQuery(): EmployeeListQuery
    {
        return new EmployeeListQuery(
            search: $this->filled('search') ? $this->string('search')->toString() : null,
            status: $this->filled('status') ? EmploymentStatus::from($this->string('status')->toString()) : null,
            departmentId: $this->filled('department_id') ? $this->integer('department_id') : null,
            highlighted: $this->filled('highlighted') ? in_array($this->string('highlighted')->toString(), ['true', '1'], true) : null,
            sort: EmployeeSort::from($this->string('sort', EmployeeSort::Name->value)->toString()),
        );
    }

    public function pageRequest(): PageRequest
    {
        return new PageRequest($this->integer('page', 1), $this->integer('per_page', 15));
    }
}
