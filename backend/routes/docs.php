<?php

use App\Http\Controllers\Docs\ApiDocumentationController;
use App\Http\Controllers\Web\WebAppController;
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

// Optional same-origin Flutter web app (config/web_app.php). Without WEB_APP_PATH every path is a plain 404.
// The pattern keeps /api and /sanctum out of it entirely, so their 404/405 behaviour is untouched.
Route::get('/{path?}', WebAppController::class)->where('path', '^(?!api(/|$)|sanctum(/|$)).*')->name('web.app');
