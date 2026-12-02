<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Application\Department\UseCases\CreateDepartment;
use App\Application\Department\UseCases\DeleteDepartment;
use App\Application\Department\UseCases\GetDepartment;
use App\Application\Department\UseCases\ListDepartments;
use App\Application\Department\UseCases\UpdateDepartment;
use App\Domain\Department\ValueObjects\DepartmentSummary;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Departments\ListDepartmentsRequest;
use App\Http\Requests\Api\V1\Departments\SaveDepartmentRequest;
use App\Http\Resources\Api\V1\DepartmentResource;
use App\Http\Resources\Api\V1\PaginatedResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;

/** API_SPECIFICATION §6. */
final class DepartmentController extends Controller
{
    public function index(ListDepartmentsRequest $request, ListDepartments $list): JsonResponse
    {
        return PaginatedResponse::make(
            $list->execute($request->criteria(), $request->pageRequest()),
            fn (DepartmentSummary $summary) => new DepartmentResource($summary),
            $request,
        );
    }

    public function show(int $department, GetDepartment $get): DepartmentResource
    {
        return new DepartmentResource($get->execute($department));
    }

    public function store(SaveDepartmentRequest $request, CreateDepartment $create): JsonResponse
    {
        $summary = $create->execute($request->toInput());

        return (new DepartmentResource($summary))->response()
            ->setStatusCode(Response::HTTP_CREATED)
            ->header('Location', route('api.v1.departments.show', ['department' => $summary->department->id()], false));
    }

    public function update(int $department, SaveDepartmentRequest $request, UpdateDepartment $update): DepartmentResource
    {
        return new DepartmentResource($update->execute($department, $request->toInput()));
    }

    public function destroy(int $department, DeleteDepartment $delete): Response
    {
        $delete->execute($department);

        return response()->noContent();
    }
}
