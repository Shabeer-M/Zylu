<?php

namespace App\Http\Exceptions;

use App\Application\Auth\Exceptions\InvalidCredentials;
use App\Application\Auth\Exceptions\TooManyLoginAttempts;
use App\Application\Auth\Exceptions\Unauthenticated;
use App\Domain\Department\Exceptions\DepartmentHasEmployees;
use App\Domain\Department\Exceptions\DepartmentNotFound;
use App\Domain\Department\Exceptions\DuplicateDepartment;
use App\Domain\Employee\Exceptions\DuplicateEmployee;
use App\Domain\Employee\Exceptions\EmployeeNotFound;
use App\Domain\Shared\Pagination\InvalidPageRequest;
use App\Http\Responses\ApiErrorResponse;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;
use Throwable;

/**
 * Maps exceptions raised while handling /api/* requests to the API error envelope
 * (docs/API_SPECIFICATION.md §3). Registered once in bootstrap/app.php.
 *
 * M1 scope: framework-level failures only. Laravel has already converted
 * ModelNotFoundException → 404, AuthorizationException → 403 and
 * TokenMismatchException → 419 before render callbacks run.
 *
 * Feature-specific codes are explicit mappings here, added with their features: M4 maps
 * InvalidCredentials → 401 INVALID_CREDENTIALS and TooManyLoginAttempts → 429 with
 * Retry-After; EMPLOYEE_NOT_FOUND, DEPARTMENT_HAS_EMPLOYEES, ... follow in M5–M6.
 * Domain and Application exceptions never carry HTTP knowledge.
 */
final class ApiExceptionRenderer
{
    /**
     * Stable codes and client-safe messages for well-known HTTP statuses.
     * Exception messages are deliberately not echoed (they can leak model or route internals).
     *
     * @var array<int, array{0: string, 1: string}>
     */
    private const HTTP_STATUS_ERRORS = [
        Response::HTTP_FORBIDDEN => ['FORBIDDEN', 'This action is unauthorized.'],
        Response::HTTP_NOT_FOUND => ['NOT_FOUND', 'The requested resource was not found.'],
        Response::HTTP_METHOD_NOT_ALLOWED => ['METHOD_NOT_ALLOWED', 'The HTTP method is not allowed for this resource.'],
        419 => ['CSRF_TOKEN_MISMATCH', 'CSRF token mismatch.'],
        Response::HTTP_TOO_MANY_REQUESTS => ['TOO_MANY_REQUESTS', 'Too many requests. Please try again later.'],
    ];

    public function __construct(private readonly bool $debug) {}

    /**
     * Returns null to let Laravel's default rendering handle the exception
     * (non-API requests, or responses an exception already carries).
     */
    public function render(Throwable $exception, Request $request): ?JsonResponse
    {
        if (! $request->is('api/*') || $exception instanceof HttpResponseException) {
            return null;
        }

        return match (true) {
            $exception instanceof ValidationException => ApiErrorResponse::make(
                Response::HTTP_UNPROCESSABLE_ENTITY,
                'VALIDATION_FAILED',
                $exception->getMessage(),
                errors: $exception->errors(),
            ),
            $exception instanceof InvalidCredentials => ApiErrorResponse::make(
                Response::HTTP_UNAUTHORIZED,
                'INVALID_CREDENTIALS',
                'The provided credentials are incorrect.',
            ),
            $exception instanceof TooManyLoginAttempts => ApiErrorResponse::make(
                Response::HTTP_TOO_MANY_REQUESTS,
                ...self::HTTP_STATUS_ERRORS[Response::HTTP_TOO_MANY_REQUESTS],
                headers: ['Retry-After' => $exception->retryAfterSeconds],
            ),
            $exception instanceof EmployeeNotFound => ApiErrorResponse::make(
                Response::HTTP_NOT_FOUND, 'EMPLOYEE_NOT_FOUND', 'Employee not found.',
            ),
            // Validation reports taken codes/emails as 422; this is the race backstop (§3).
            $exception instanceof DuplicateEmployee => ApiErrorResponse::make(
                Response::HTTP_CONFLICT, 'DUPLICATE_EMPLOYEE', $exception->getMessage(),
            ),
            $exception instanceof DepartmentNotFound => ApiErrorResponse::make(
                Response::HTTP_NOT_FOUND, 'DEPARTMENT_NOT_FOUND', 'Department not found.',
            ),
            $exception instanceof DepartmentHasEmployees => ApiErrorResponse::make(
                Response::HTTP_CONFLICT, 'DEPARTMENT_HAS_EMPLOYEES', 'The department still has employees and cannot be deleted.',
            ),
            // Validation normally reports a taken name; this is the race backstop, in the same 422 shape.
            $exception instanceof DuplicateDepartment => ApiErrorResponse::make(
                Response::HTTP_UNPROCESSABLE_ENTITY, 'VALIDATION_FAILED', 'The name has already been taken.',
                errors: ['name' => ['The name has already been taken.']],
            ),
            $exception instanceof InvalidPageRequest => ApiErrorResponse::make(
                Response::HTTP_UNPROCESSABLE_ENTITY, 'VALIDATION_FAILED', 'The page is out of range.',
                errors: ['page' => ['The page is out of range.']],
            ),
            $exception instanceof AuthenticationException, $exception instanceof Unauthenticated => ApiErrorResponse::make(
                Response::HTTP_UNAUTHORIZED,
                'UNAUTHENTICATED',
                'Unauthenticated.',
            ),
            $exception instanceof HttpExceptionInterface => $this->fromHttpException($exception),
            default => $this->serverError($exception),
        };
    }

    private function fromHttpException(HttpExceptionInterface $exception): JsonResponse
    {
        $status = $exception->getStatusCode();

        if ($status >= Response::HTTP_INTERNAL_SERVER_ERROR) {
            return $status === Response::HTTP_INTERNAL_SERVER_ERROR
                ? $this->serverError($exception)
                : $this->derivedError($status, $exception->getHeaders());
        }

        if (isset(self::HTTP_STATUS_ERRORS[$status])) {
            [$code, $message] = self::HTTP_STATUS_ERRORS[$status];

            return ApiErrorResponse::make($status, $code, $message, headers: $exception->getHeaders());
        }

        return $this->derivedError($status, $exception->getHeaders());
    }

    /**
     * Any other status gets a code derived from its standard reason phrase
     * (400 → BAD_REQUEST, 503 → SERVICE_UNAVAILABLE).
     *
     * @param  array<string, string|int|array<int, string>>  $headers
     */
    private function derivedError(int $status, array $headers): JsonResponse
    {
        $phrase = Response::$statusTexts[$status] ?? 'Error';

        return ApiErrorResponse::make(
            $status,
            trim((string) preg_replace('/[^A-Z0-9]+/', '_', Str::upper($phrase)), '_'),
            $phrase.'.',
            headers: $headers,
        );
    }

    private function serverError(Throwable $exception): JsonResponse
    {
        $debug = $this->debug
            ? [
                'exception' => $exception::class,
                'message' => $exception->getMessage(),
                'location' => $exception->getFile().':'.$exception->getLine(),
            ]
            : null;

        return ApiErrorResponse::make(
            Response::HTTP_INTERNAL_SERVER_ERROR,
            'SERVER_ERROR',
            'Server error.',
            debug: $debug,
        );
    }
}
