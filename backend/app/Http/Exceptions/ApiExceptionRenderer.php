<?php

namespace App\Http\Exceptions;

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
 * Domain-specific codes (EMPLOYEE_NOT_FOUND, DEPARTMENT_HAS_EMPLOYEES,
 * DUPLICATE_EMPLOYEE, INVALID_CREDENTIALS, ...) are added with their features
 * in M4–M6 as explicit mappings here; Domain exceptions never carry HTTP knowledge.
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
            $exception instanceof AuthenticationException => ApiErrorResponse::make(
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
