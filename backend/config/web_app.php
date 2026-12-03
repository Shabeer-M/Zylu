<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Same-origin Flutter web app
    |--------------------------------------------------------------------------
    |
    | Optional. When WEB_APP_PATH points at a directory holding a Flutter web build (`flutter build web`),
    | Laravel serves it next to the API: existing files are returned as they are and every other
    | GET request outside /api and /sanctum receives index.html (the app uses path URLs). One origin
    | means the web client's session cookie is first-party (no CORS, no cross-site cookie), which is
    | what makes a free single-host deployment work (docs/DEPLOYMENT.md). Unset by default: the API
    | then behaves exactly as before.
    |
    */

    'path' => env('WEB_APP_PATH'),

];
