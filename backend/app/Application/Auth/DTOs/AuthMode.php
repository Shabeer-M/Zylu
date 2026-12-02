<?php

declare(strict_types=1);

namespace App\Application\Auth\DTOs;

/**
 * How a login is completed (API_SPECIFICATION §4.1). Chosen solely from whether the request is
 * stateful (Sanctum first-party origin): there is no fallback between the two.
 */
enum AuthMode
{
    /** Stateful web request: a session is started; no token is ever issued. */
    case Session;

    /** Any other request: a personal access token is issued; device_name is required. */
    case Token;
}
