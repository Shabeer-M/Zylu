<?php

declare(strict_types=1);

namespace App\Infrastructure\Persistence\Models;

use App\Domain\Employee\Enums\EmploymentStatus;
use Database\Factories\EmployeeModelFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Table;
use Illuminate\Database\Eloquent\Attributes\UseFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * Eloquent row model for `employees`. Infrastructure only (ADR-001).
 *
 * joining_date is deliberately NOT cast to a Carbon instance: the DATE column is read and written
 * as a plain "Y-m-d" string so no timezone can shift it (BR-6). No derived columns exist (BR-7).
 *
 * @property int $id
 * @property string $employee_code
 * @property string $first_name
 * @property string $last_name
 * @property string $email
 * @property string|null $phone
 * @property string $designation
 * @property int $department_id
 * @property string $joining_date
 * @property EmploymentStatus $status
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 * @property-read DepartmentModel|null $department
 */
#[Table('employees')]
#[Fillable(['employee_code', 'first_name', 'last_name', 'email', 'phone', 'designation', 'department_id', 'joining_date', 'status'])]
#[UseFactory(EmployeeModelFactory::class)]
final class EmployeeModel extends Model
{
    /** @use HasFactory<EmployeeModelFactory> */
    use HasFactory;

    /**
     * @return BelongsTo<DepartmentModel, $this>
     */
    public function department(): BelongsTo
    {
        return $this->belongsTo(DepartmentModel::class, 'department_id');
    }

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'status' => EmploymentStatus::class,
        ];
    }
}
