<?php

use App\Http\Controllers\Docs\ApiDocumentationController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| API documentation routes
|--------------------------------------------------------------------------
|
| Loaded without the `api` middleware group on purpose: they return HTML, JS and CSS, need no
| session, CSRF or rate limit, and must not be forced to JSON. They are read-only GET routes.
|
*/

Route::prefix('api')->group(function (): void {
    Route::get('documentation', [ApiDocumentationController::class, 'ui'])->name('docs.ui');
    Route::get('documentation/assets/{file}', [ApiDocumentationController::class, 'asset'])
        ->where('file', '[A-Za-z0-9._-]+')->name('docs.asset');
    Route::get('openapi.json', [ApiDocumentationController::class, 'specification'])->name('docs.openapi');
});
