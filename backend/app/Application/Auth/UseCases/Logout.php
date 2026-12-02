<?php

declare(strict_types=1);

namespace App\Application\Auth\UseCases;

use App\Application\Auth\Contracts\Authenticator;

/** Revokes the current credential: only this bearer token, or this web session (§4.2). */
final class Logout
{
    public function __construct(private readonly Authenticator $authenticator) {}

    public function execute(): void
    {
        $this->authenticator->revokeCurrent();
    }
}
