<?php

/*
|--------------------------------------------------------------------------
| Cross-Origin Resource Sharing (CORS)
|--------------------------------------------------------------------------
|
| SECURITY_DESIGN §7. Exact origins only, from CORS_ALLOWED_ORIGINS (comma-separated, e.g.
| http://localhost:8080 in development). Never "*": credentials (the Sanctum session cookie) are
| allowed, and "*" is invalid with credentials. Unset → no cross-origin browser access at all.
| CORS is not an access control; native mobile clients are not subject to it.
|
*/

return [

    'paths' => ['api/*', 'sanctum/csrf-cookie'],

    'allowed_methods' => ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],

    'allowed_origins' => array_values(array_filter(array_map(
        'trim',
        explode(',', (string) env('CORS_ALLOWED_ORIGINS', '')),
    ), fn (string $origin): bool => $origin !== '' && $origin !== '*')),

    'allowed_origins_patterns' => [],

    'allowed_headers' => ['Accept', 'Authorization', 'Content-Type', 'X-Requested-With', 'X-XSRF-TOKEN'],

    'exposed_headers' => [],

    'max_age' => 600,

    'supports_credentials' => true,

];
