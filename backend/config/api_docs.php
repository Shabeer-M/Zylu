<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Public API documentation
    |--------------------------------------------------------------------------
    |
    | Swagger UI at /api/documentation and the raw OpenAPI document at /api/openapi.json.
    | The documentation contains no secrets, but you may switch it off in an environment where the
    | API surface should not be advertised (set API_DOCS_ENABLED=false; both routes then return 404).
    |
    */

    'enabled' => (bool) env('API_DOCS_ENABLED', true),

    /** The hand-authored OpenAPI 3 source of truth (checked against the routes by a test). */
    'specification' => resource_path('openapi/openapi.yaml'),

];
