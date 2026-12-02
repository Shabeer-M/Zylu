<?php

declare(strict_types=1);

namespace App\Infrastructure\Persistence\Models;

use Database\Factories\DepartmentModelFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Table;
use Illuminate\Database\Eloquent\Attributes\UseFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * Eloquent row model for `departments`. Infrastructure only: it never leaves the repositories;
 * the Domain sees App\Domain\Department\Entities\Department (ADR-001).
 *
 * @property int $id
 * @property string $name
 * @property string|null $description
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 * @property int|null $employees_count
 */
#[Table('departments')]
#[Fillable(['name', 'description'])]
#[UseFactory(DepartmentModelFactory::class)]
final class DepartmentModel extends Model
{
    /** @use HasFactory<DepartmentModelFactory> */
    use HasFactory;

    /**
     * @return HasMany<EmployeeModel, $this>
     */
    public function employees(): HasMany
    {
        return $this->hasMany(EmployeeModel::class, 'department_id');
    }
}
