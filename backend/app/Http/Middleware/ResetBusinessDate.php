<?php

declare(strict_types=1);

namespace App\Http\Middleware;

use App\Application\Shared\BusinessDate;
use Closure;
use Illuminate\Contracts\Container\Container;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Starts every HTTP request without a BusinessDate instance (ADR-002 §3).
 *
 * Registered as the FIRST global middleware, so whatever was captured earlier in the process
 * (a previous request, an exception that escaped the kernel, a termination callback, or code
 * that ran before the first request) can never be reused. It only forgets the instance: it
 * never resolves BusinessDate or reads the Clock, so the date is still captured lazily, once,
 * the first time something in this request asks for it.
 *
 * Queue workers are unaffected: Laravel's worker resets scoped instances before every job.
 */
final class ResetBusinessDate
{
    public function __construct(private readonly Container $container) {}

    public function handle(Request $request, Closure $next): Response
    {
        $this->container->forgetInstance(BusinessDate::class);

        return $next($request);
    }
}
