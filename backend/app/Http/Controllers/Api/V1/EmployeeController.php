<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1;

use App\Application\Employee\DTOs\LongServiceStatus;
use App\Application\Employee\UseCases\CreateEmployee;
use App\Application\Employee\UseCases\DeleteEmployee;
use App\Application\Employee\UseCases\GetEmployee;
use App\Application\Employee\UseCases\ListEmployees;
use App\Application\Employee\UseCases\UpdateEmployee;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Employees\ListEmployeesRequest;
use App\Http\Requests\Api\V1\Employees\SaveEmployeeRequest;
use App\Http\Resources\Api\V1\EmployeeResource;
use App\Http\Resources\Api\V1\PaginatedResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;

/** API_SPECIFICATION §5. */
final class EmployeeController extends Controller
{
    public function index(ListEmployeesRequest $request, ListEmployees $list): JsonResponse
    {
        $result = $list->execute($request->toQuery(), $request->pageRequest());

        return PaginatedResponse::make(
            $result->page,
            fn (LongServiceStatus $status) => new EmployeeResource($status),
            $request,
            ['as_of' => $result->asOf->toString()],
        );
    }

    public function show(int $employee, GetEmployee $get): EmployeeResource
    {
        return new EmployeeResource($get->execute($employee));
    }

    public function store(SaveEmployeeRequest $request, CreateEmployee $create): JsonResponse
    {
        $status = $create->execute($request->toInput());

        return (new EmployeeResource($status))->response()
            ->setStatusCode(Response::HTTP_CREATED)
            ->header('Location', route('api.v1.employees.show', ['employee' => $status->employee->id()], false));
    }

    public function update(int $employee, SaveEmployeeRequest $request, UpdateEmployee $update): EmployeeResource
    {
        return new EmployeeResource($update->execute($employee, $request->toInput()));
    }

    public function destroy(int $employee, DeleteEmployee $delete): Response
    {
        $delete->execute($employee);

        return response()->noContent();
    }
}
