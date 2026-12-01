<?php

namespace App\Http\Responses;

use Illuminate\Http\JsonResponse;

/**
 * Builds the single API error envelope defined in docs/API_SPECIFICATION.md §3:
 *
 *     { "message": "...", "code": "MACHINE_READABLE_CODE", "errors": { ... } }
 *
 * `errors` is present only for validation failures (422).
 */
final class ApiErrorResponse
{
    /**
     * @param  array<string, array<int, string>>|null  $errors  Field errors (422 only).
     * @param  array<string, string|int|array<int, string>>  $headers
     * @param  array<string, mixed>|null  $debug  Diagnostic details, only when APP_DEBUG is enabled.
     */
    public static function make(
        int $status,
        string $code,
        string $message,
        ?array $errors = null,
        array $headers = [],
        ?array $debug = null,
    ): JsonResponse {
        $body = ['message' => $message, 'code' => $code];

        if ($errors !== null) {
            $body['errors'] = $errors;
        }

        if ($debug !== null) {
            $body['debug'] = $debug;
        }

        return new JsonResponse($body, $status, $headers);
    }
}
