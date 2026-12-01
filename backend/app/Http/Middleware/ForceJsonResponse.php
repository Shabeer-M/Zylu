<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Treats every API request as a JSON request, regardless of the client's Accept header,
 * so validation errors, redirects-to-login and error pages are never rendered as HTML
 * (docs/API_SPECIFICATION.md: "JSON is forced for all /api/* responses").
 */
final class ForceJsonResponse
{
    public function handle(Request $request, Closure $next): Response
    {
        $request->headers->set('Accept', 'application/json');

        return $next($request);
    }
}
