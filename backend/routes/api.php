<?php

use App\Http\Controllers\Api\V1\AuthController;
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
    });
});
