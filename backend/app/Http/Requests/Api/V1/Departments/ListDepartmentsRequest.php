<?php

declare(strict_types=1);

namespace App\Http\Requests\Api\V1\Departments;

use App\Domain\Department\Enums\DepartmentSort;
use App\Domain\Department\ValueObjects\DepartmentCriteria;
use App\Domain\Shared\Pagination\PageRequest;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/** GET /api/v1/departments (API_SPECIFICATION §6.2). */
final class ListDepartmentsRequest extends FormRequest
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
            'sort' => ['sometimes', Rule::enum(DepartmentSort::class)],
        ];
    }

    public function criteria(): DepartmentCriteria
    {
        return new DepartmentCriteria(
            search: $this->filled('search') ? $this->string('search')->toString() : null,
            sort: DepartmentSort::from($this->string('sort', DepartmentSort::Name->value)->toString()),
        );
    }

    public function pageRequest(): PageRequest
    {
        return new PageRequest($this->integer('page', 1), $this->integer('per_page', 50));
    }
}
