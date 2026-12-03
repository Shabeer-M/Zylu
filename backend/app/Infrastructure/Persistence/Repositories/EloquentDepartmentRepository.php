<?php

declare(strict_types=1);

namespace App\Infrastructure\Persistence\Repositories;

use App\Domain\Department\Entities\Department;
use App\Domain\Department\Enums\DepartmentSort;
use App\Domain\Department\Exceptions\DepartmentHasEmployees;
use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Department\Exceptions\DuplicateDepartment;
use App\Domain\Department\Repositories\DepartmentRepository;
use App\Domain\Department\ValueObjects\DepartmentCriteria;
use App\Domain\Department\ValueObjects\DepartmentSummary;
use App\Domain\Shared\Pagination\PageRequest;
use App\Domain\Shared\Pagination\PaginatedResult;
use App\Infrastructure\Persistence\Mappers\DepartmentMapper;
use App\Infrastructure\Persistence\Models\DepartmentModel;
use App\Infrastructure\Persistence\Support\ConstraintViolation;
use App\Infrastructure\Persistence\Support\LikePattern;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\QueryException;
use Illuminate\Database\UniqueConstraintViolationException;
use LogicException;

final class EloquentDepartmentRepository implements DepartmentRepository
{
    public function __construct(private readonly DepartmentMapper $mapper) {}

    public function findById(int $id): ?Department
    {
        $model = DepartmentModel::query()->find($id);

        return $model === null ? null : $this->mapper->toEntity($model);
    }

    public function findSummaryById(int $id): ?DepartmentSummary
    {
        $model = DepartmentModel::query()->withCount('employees')->find($id);

        return $model === null ? null : $this->mapper->toSummary($model);
    }

    public function count(DepartmentCriteria $criteria): int
    {
        return $this->filtered($criteria)->count();
    }

    public function paginate(DepartmentCriteria $criteria, PageRequest $page): PaginatedResult
    {
        $query = $this->filtered($criteria);

        $total = (clone $query)->count();

        $this->applySort($query, $criteria->sort);
        $models = $query->withCount('employees')->forPage($page->page, $page->perPage)->get();

        return new PaginatedResult(
            array_values($models->map(fn (DepartmentModel $model) => $this->mapper->toSummary($model))->all()),
            $total,
            $page,
        );
    }

    public function create(Department $department): Department
    {
        if ($department->id() !== null) {
            throw new LogicException('Only a department without an id can be created.');
        }

        $model = new DepartmentModel($this->mapper->toAttributes($department));
        $this->save($model, $department);

        return $this->mapper->toEntity($model->refresh());
    }

    public function update(Department $department): Department
    {
        $id = $department->id() ?? throw new LogicException('Only a persisted department can be updated.');
        $model = DepartmentModel::query()->find($id) ?? throw new DepartmentNotFound($id);

        $model->fill($this->mapper->toAttributes($department));
        $this->save($model, $department);

        return $this->mapper->toEntity($model->refresh());
    }

    public function delete(int $id): void
    {
        try {
            $deleted = DepartmentModel::query()->whereKey($id)->delete();
        } catch (QueryException $exception) {
            if (ConstraintViolation::isRowReferenced($exception)) {
                throw new DepartmentHasEmployees($id);
            }

            throw $exception;
        }

        if ($deleted === 0) {
            throw new DepartmentNotFound($id);
        }
    }

    public function existsByName(string $name, ?int $exceptId = null): bool
    {
        return DepartmentModel::query()
            ->where('name', $name)
            ->when($exceptId !== null, fn (Builder $query) => $query->whereKeyNot($exceptId))
            ->exists();
    }

    /**
     * @return Builder<DepartmentModel>
     */
    private function filtered(DepartmentCriteria $criteria): Builder
    {
        $query = DepartmentModel::query();

        if ($criteria->search !== null) {
            $query->whereRaw('name LIKE ? '.LikePattern::ESCAPE_CLAUSE, [LikePattern::contains($criteria->search)]);
        }

        return $query;
    }

    private function save(DepartmentModel $model, Department $department): void
    {
        try {
            $model->save();
        } catch (UniqueConstraintViolationException) {
            throw new DuplicateDepartment($department->name());
        }
    }

    /**
     * @param  Builder<DepartmentModel>  $query
     */
    private function applySort(Builder $query, DepartmentSort $sort): void
    {
        match ($sort) {
            DepartmentSort::Name => $query->orderBy('name'),
            DepartmentSort::NameDesc => $query->orderByDesc('name'),
            DepartmentSort::CreatedAt => $query->orderBy('created_at'),
            DepartmentSort::CreatedAtDesc => $query->orderByDesc('created_at'),
        };

        $query->orderBy('id'); // unique tie-breaker: deterministic pages
    }
}
