<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use Closure;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * M4 decision B: a request from the stateful web origin (the only requests that get a session on
 * /api, because Sanctum starts one solely for SANCTUM_STATEFUL_DOMAINS) must not carry a bearer
 * token. Sanctum would otherwise silently prefer the session, or fall back to the token when there
 * is no session user. The request is refused with 401 UNAUTHENTICATED instead.
 *
 * Mobile and other non-stateful clients have no session here and are unaffected. This is not an
 * access control: a client can drop its Origin/Referer and use token mode (SECURITY_DESIGN §2.4).
 */
final class RejectBearerTokensOnStatefulRequests
{
    public function handle(Request $request, Closure $next): Response
    {
        if ($request->hasSession() && $request->headers->has('Authorization') && $request->bearerToken() !== null) {
            throw new AuthenticationException;
        }

        return $next($request);
    }
}
