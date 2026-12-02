<?php

namespace Tests\Support\Auth;

use Illuminate\Foundation\Http\Middleware\ValidateCsrfToken;

/**
 * Laravel's CSRF middleware deliberately does nothing while unit tests run. This subclass keeps
 * every other behaviour and enforces the check, so session tests prove 419 and the XSRF flow.
 * Installed through Sanctum's own `sanctum.middleware.validate_csrf_token` hook.
 */
final class EnforcedCsrfToken extends ValidateCsrfToken
{
    protected function runningUnitTests(): bool
    {
        return false;
    }
}
