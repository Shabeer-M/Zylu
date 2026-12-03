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
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Route;
use Symfony\Component\HttpKernel\Exception\MethodNotAllowedHttpException;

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

        // Behind a TLS-terminating proxy (every managed host) the client's IP and scheme arrive in
        // X-Forwarded-* headers. TRUSTED_PROXIES says which immediate peers may set them:
        //   unset / empty : nobody (local development; forwarded headers are ignored)
        //   private       : only private-network peers (loopback, 10/8, 172.16/12, 192.168/16, ...);
        //                   a request reaching the app directly from the internet is NOT trusted
        //   REMOTE_ADDR   : whichever single peer is connected (only safe if nothing else can reach the app)
        //   a.b.c.d,e.f.g.h/24 : explicit addresses or CIDR ranges
        //   *             : every peer. Anyone who can reach the app directly can then spoof their IP
        //                   (and so sidestep the IP-based login throttle); avoid it.
        // Read from the process environment: this file runs before configuration is loaded, so set it
        // as a real environment variable on the host (docs/DEPLOYMENT.md), not only in a cached .env.
        $trustedProxies = $_SERVER['TRUSTED_PROXIES'] ?? $_ENV['TRUSTED_PROXIES'] ?? getenv('TRUSTED_PROXIES');
        if (is_string($trustedProxies) && trim($trustedProxies) !== '') {
            $entries = array_map(
                fn (string $entry): string => strtolower($entry) === 'private' ? 'PRIVATE_SUBNETS' : $entry,
                array_map('trim', explode(',', $trustedProxies)),
            );
            // "*" is only understood as a lone string, never inside a list.
            $middleware->trustProxies(at: in_array('*', $entries, true) ? '*' : $entries);
        }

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

        // The web-app catch-all route (GET only) makes every non-API path "exist" for GET, so an
        // unsupported verb on one (POST /foo) would be a 405. Those paths are unknown resources:
        // answer 404, as they were before the catch-all. Real GET routes (/up, /api/..., /sanctum/...)
        // keep their normal 405.
        $exceptions->render(function (MethodNotAllowedHttpException $exception, Request $request) {
            if ($request->is('api/*') || $request->is('sanctum/*')) {
                return null;
            }

            try {
                $route = app('router')->getRoutes()->match(Request::create($request->getPathInfo(), 'GET'));
            } catch (Throwable) {
                return null;
            }

            if ($route->getName() !== 'web.app') {
                return null;
            }

            return $request->expectsJson()
                ? new JsonResponse(['message' => 'The requested resource was not found.', 'code' => 'NOT_FOUND'], 404)
                : new Response('Not Found', 404, ['Content-Type' => 'text/plain; charset=UTF-8']);
        });

        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*') || $request->expectsJson(),
        );

        $exceptions->render(
            fn (Throwable $exception, Request $request) => (new ApiExceptionRenderer((bool) config('app.debug')))
                ->render($exception, $request),
        );
    })->create();
