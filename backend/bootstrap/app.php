<?php

use App\Application\Auth\Exceptions\InvalidCredentials;
use App\Application\Auth\Exceptions\TooManyLoginAttempts;
use App\Application\Auth\Exceptions\Unauthenticated;
use App\Domain\Department\Exceptions\DepartmentHasEmployees;
use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Department\Exceptions\DuplicateDepartment;
use App\Domain\Employee\Exceptions\DuplicateEmployee;
use App\Domain\Employee\Exceptions\EmployeeNotFound;
use App\Domain\Shared\Pagination\InvalidPageRequest;
use App\Http\Exceptions\ApiExceptionRenderer;
use App\Http\Middleware\ForceJsonResponse;
use App\Http\Middleware\RejectBearerTokensOnStatefulRequests;
use App\Http\Middleware\ResetBusinessDate;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
        then: function (): void {
            // Swagger UI and the OpenAPI document: plain GET routes without the api middleware group.
            Route::group([], base_path('routes/docs.php'));
        },
    )
    ->withMiddleware(function (Middleware $middleware): void {
        // First global middleware: every request starts without a captured business date (ADR-002 §3).
        $middleware->prepend(ResetBusinessDate::class);

        $middleware->api(prepend: [ForceJsonResponse::class]);

        // Sanctum SPA authentication: requests from SANCTUM_STATEFUL_DOMAINS get cookies, a session
        // and CSRF validation (SECURITY_DESIGN §2.3). Such requests may not also carry a bearer token.
        $middleware->statefulApi();
        $middleware->api(append: [RejectBearerTokensOnStatefulRequests::class]);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        // Expected outcomes rendered as 4xx envelopes, not error reports (authentication failures
        // are logged by the authenticator and limiter with an email hash only).
        $exceptions->dontReport([
            InvalidCredentials::class, TooManyLoginAttempts::class, Unauthenticated::class,
            DepartmentNotFound::class, DepartmentHasEmployees::class, DuplicateDepartment::class, InvalidPageRequest::class,
            EmployeeNotFound::class, DuplicateEmployee::class,
        ]);

        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*') || $request->expectsJson(),
        );

        $exceptions->render(
            fn (Throwable $exception, Request $request) => (new ApiExceptionRenderer((bool) config('app.debug')))
                ->render($exception, $request),
        );
    })->create();
