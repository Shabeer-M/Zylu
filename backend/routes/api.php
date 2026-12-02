<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\DashboardController;
use App\Http\Controllers\Api\V1\DepartmentController;
use App\Http\Controllers\Api\V1\EmployeeController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| API Routes — /api/v1
|--------------------------------------------------------------------------
|
| Versioned API (docs/API_SPECIFICATION.md). Authentication (M4); departments (M5) and
| employees (M6) join the authenticated group. There is no registration route (C1).
|
| Login is not wrapped in a throttle middleware: the Login use case enforces the failed-login
| limit (5 failed attempts per normalised email + IP per minute; successes never count).
|
*/

Route::prefix('v1')->name('api.v1.')->group(function (): void {
    Route::post('auth/login', [AuthController::class, 'login'])->name('auth.login');

    Route::middleware(['auth:sanctum', 'throttle:api'])->group(function (): void {
        Route::post('auth/logout', [AuthController::class, 'logout'])->name('auth.logout');
        Route::get('auth/me', [AuthController::class, 'me'])->name('auth.me');

        Route::get('dashboard/summary', [DashboardController::class, 'summary'])->name('dashboard.summary');

        Route::controller(EmployeeController::class)->prefix('employees')->name('employees.')->group(function (): void {
            Route::get('/', 'index')->name('index');
            Route::post('/', 'store')->name('store');
            Route::get('{employee}', 'show')->whereNumber('employee')->name('show');
            Route::put('{employee}', 'update')->whereNumber('employee')->name('update');
            Route::delete('{employee}', 'destroy')->whereNumber('employee')->name('destroy');
        });

        Route::controller(DepartmentController::class)->prefix('departments')->name('departments.')->group(function (): void {
            Route::get('/', 'index')->name('index');
            Route::post('/', 'store')->name('store');
            Route::get('{department}', 'show')->whereNumber('department')->name('show');
            Route::put('{department}', 'update')->whereNumber('department')->name('update');
            Route::delete('{department}', 'destroy')->whereNumber('department')->name('destroy');
        });
    });
});
