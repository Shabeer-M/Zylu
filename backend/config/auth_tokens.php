<?php

/*
|--------------------------------------------------------------------------
| Personal access tokens (mobile clients)
|--------------------------------------------------------------------------
|
| Every token gets its own expires_at = issue time + ttl_minutes (SECURITY_DESIGN §2.1).
| Sanctum's global `expiration` stays null, so this is the single expiry mechanism.
| Validated at boot (AppServiceProvider): a whole number of minutes from 1 to 525600 (365 days).
| Unset → the documented default of 10080 (7 days); set but empty or invalid → boot fails.
|
*/

return [

    'ttl_minutes' => env('AUTH_TOKEN_TTL_MINUTES', 10080),

];
