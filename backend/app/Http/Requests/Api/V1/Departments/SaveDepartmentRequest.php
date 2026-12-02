<?php

declare(strict_types=1);

namespace App\Http\Requests\Api\V1\Departments;

use App\Application\Department\DTOs\DepartmentInput;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * POST and PUT /api/v1/departments (API_SPECIFICATION §6.4–§6.5). Strings are already trimmed
 * (and empty ones nulled) by Laravel's global middleware. Uniqueness is case-insensitive through
 * the utf8mb4_0900_ai_ci collation and ignores the department being updated.
 */
final class SaveDepartmentRequest extends FormRequest
{
    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        $id = $this->route('department');

        return [
            'name' => ['required', 'string', 'min:2', 'max:100', Rule::unique('departments', 'name')->ignore(is_numeric($id) ? (int) $id : null)],
            'description' => ['nullable', 'string', 'max:1000'],
        ];
    }

    public function toInput(): DepartmentInput
    {
        return new DepartmentInput(
            $this->string('name')->toString(),
            $this->filled('description') ? $this->string('description')->toString() : null,
        );
    }
}
