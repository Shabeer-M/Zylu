<?php

use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| API Routes — /api/v1
|--------------------------------------------------------------------------
|
| Versioned API (docs/API_SPECIFICATION.md). Routes are added per milestone:
| authentication (M4), departments (M5), employees (M6). M1 only establishes
| the versioned prefix, JSON responses and exception rendering.
|
*/

Route::prefix('v1')->name('api.v1.')->group(function (): void {
    //
});
