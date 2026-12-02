<?php

declare(strict_types=1);

namespace App\Infrastructure\Persistence\Repositories;

use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Employee\Entities\Employee;
use App\Domain\Employee\Enums\EmployeeSort;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Employee\Exceptions\DuplicateEmployee;
use App\Domain\Employee\Exceptions\EmployeeNotFound;
use App\Domain\Employee\Repositories\EmployeeRepository;
use App\Domain\Employee\ValueObjects\EmployeeCriteria;
use App\Domain\Employee\ValueObjects\HighlightFilter;
use App\Domain\Shared\Pagination\PageRequest;
use App\Domain\Shared\Pagination\PaginatedResult;
use App\Infrastructure\Persistence\Mappers\EmployeeMapper;
use App\Infrastructure\Persistence\Models\EmployeeModel;
use App\Infrastructure\Persistence\Support\ConstraintViolation;
use App\Infrastructure\Persistence\Support\LikePattern;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\QueryException;
use Illuminate\Database\UniqueConstraintViolationException;
use LogicException;

final class EloquentEmployeeRepository implements EmployeeRepository
{
    /** Columns searched with a "contains" match, plus the derived "first last" name (API §5.2.1). */
    private const SEARCH_COLUMNS = ['first_name', 'last_name', 'email', 'employee_code'];

    public function __construct(private readonly EmployeeMapper $mapper) {}

    public function findById(int $id): ?Employee
    {
        $model = $this->withDepartment()->find($id);

        return $model === null ? null : $this->mapper->toEntity($model);
    }

    public function count(EmployeeCriteria $criteria): int
    {
        $query = EmployeeModel::query();
        $this->applyFilters($query, $criteria);

        return $query->count();
    }

    public function paginate(EmployeeCriteria $criteria, PageRequest $page): PaginatedResult
    {
        $query = EmployeeModel::query();
        $this->applyFilters($query, $criteria);

        $total = (clone $query)->count();

        $this->applySort($query, $criteria->sort);
        $models = $query->with('department:id,name')->forPage($page->page, $page->perPage)->get();

        return new PaginatedResult(
            array_values($models->map(fn (EmployeeModel $model) => $this->mapper->toEntity($model))->all()),
            $total,
            $page,
        );
    }

    public function create(Employee $employee): Employee
    {
        if ($employee->id() !== null) {
            throw new LogicException('Only an employee without an id can be created.');
        }

        $model = new EmployeeModel($this->mapper->toAttributes($employee));
        $this->save($model, $employee);

        return $this->findById($model->id) ?? throw new EmployeeNotFound($model->id);
    }

    public function update(Employee $employee): Employee
    {
        $id = $employee->id() ?? throw new LogicException('Only a persisted employee can be updated.');
        $model = EmployeeModel::query()->find($id) ?? throw new EmployeeNotFound($id);

        $model->fill($this->mapper->toAttributes($employee));
        $this->save($model, $employee);

        return $this->findById($id) ?? throw new EmployeeNotFound($id);
    }

    public function delete(int $id): void
    {
        // Hard delete (D4): the row is removed; nothing references employees.
        if (EmployeeModel::query()->whereKey($id)->delete() === 0) {
            throw new EmployeeNotFound($id);
        }
    }

    public function existsByEmployeeCode(string $employeeCode, ?int $exceptId = null): bool
    {
        return $this->existsWhere('employee_code', $employeeCode, $exceptId);
    }

    public function existsByEmail(string $email, ?int $exceptId = null): bool
    {
        return $this->existsWhere('email', $email, $exceptId);
    }

    public function countByDepartment(int $departmentId): int
    {
        return EmployeeModel::query()->where('department_id', $departmentId)->count();
    }

    /**
     * @return Builder<EmployeeModel>
     */
    private function withDepartment(): Builder
    {
        return EmployeeModel::query()->with('department:id,name');
    }

    private function save(EmployeeModel $model, Employee $employee): void
    {
        try {
            $model->save();
        } catch (UniqueConstraintViolationException $exception) {
            throw new DuplicateEmployee(
                ConstraintViolation::violatesIndex($exception, 'employees_email_unique')
                    ? DuplicateEmployee::FIELD_EMAIL
                    : DuplicateEmployee::FIELD_EMPLOYEE_CODE,
            );
        } catch (QueryException $exception) {
            if (ConstraintViolation::isMissingParentRow($exception)) {
                throw new DepartmentNotFound($employee->department()->id);
            }

            throw $exception;
        }
    }

    private function existsWhere(string $column, string $value, ?int $exceptId): bool
    {
        return EmployeeModel::query()
            ->where($column, $value)
            ->when($exceptId !== null, fn (Builder $query) => $query->whereKeyNot($exceptId))
            ->exists();
    }

    /**
     * @param  Builder<EmployeeModel>  $query
     */
    private function applyFilters(Builder $query, EmployeeCriteria $criteria): void
    {
        if ($criteria->search !== null) {
            $pattern = LikePattern::contains($criteria->search);

            $query->where(function (Builder $search) use ($pattern): void {
                foreach (self::SEARCH_COLUMNS as $column) {
                    $search->orWhereRaw("`{$column}` LIKE ? ".LikePattern::ESCAPE_CLAUSE, [$pattern]);
                }

                $search->orWhereRaw("CONCAT(`first_name`, ' ', `last_name`) LIKE ? ".LikePattern::ESCAPE_CLAUSE, [$pattern]);
            });
        }

        if ($criteria->status !== null) {
            $query->where('status', $criteria->status->value);
        }

        if ($criteria->departmentId !== null) {
            $query->where('department_id', $criteria->departmentId);
        }

        if ($criteria->highlight !== null) {
            $this->applyHighlight($query, $criteria->highlight);
        }
    }

    /**
     * ADR-002 §5: the cutoff comes from LongServiceHighlightPolicy; this only expresses
     * `status = active AND joining_date < cutoff` (or its negation) in SQL. No date functions.
     *
     * @param  Builder<EmployeeModel>  $query
     */
    private function applyHighlight(Builder $query, HighlightFilter $filter): void
    {
        $active = EmploymentStatus::Active->value;
        $cutoff = $filter->qualifyingJoinedBefore->toString();

        if ($filter->highlighted) {
            $query->where('status', $active)->where('joining_date', '<', $cutoff);

            return;
        }

        $query->where(function (Builder $notHighlighted) use ($active, $cutoff): void {
            $notHighlighted->where('status', '<>', $active)->orWhere('joining_date', '>=', $cutoff);
        });
    }

    /**
     * @param  Builder<EmployeeModel>  $query
     */
    private function applySort(Builder $query, EmployeeSort $sort): void
    {
        match ($sort) {
            EmployeeSort::Name => $query->orderBy('last_name')->orderBy('first_name'),
            EmployeeSort::NameDesc => $query->orderByDesc('last_name')->orderByDesc('first_name'),
            EmployeeSort::JoiningDate => $query->orderBy('joining_date'),
            EmployeeSort::JoiningDateDesc => $query->orderByDesc('joining_date'),
            EmployeeSort::EmployeeCode => $query->orderBy('employee_code'),
            EmployeeSort::EmployeeCodeDesc => $query->orderByDesc('employee_code'),
            EmployeeSort::CreatedAt => $query->orderBy('created_at'),
            EmployeeSort::CreatedAtDesc => $query->orderByDesc('created_at'),
        };

        $query->orderBy('id'); // unique tie-breaker: deterministic pages
    }
}
