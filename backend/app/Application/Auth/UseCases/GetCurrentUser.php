<?php

declare(strict_types=1);

namespace App\Application\Auth\UseCases;

use App\Application\Auth\Contracts\Authenticator;
use App\Application\Auth\DTOs\AuthenticatedUser;
use App\Application\Auth\Exceptions\Unauthenticated;

final class GetCurrentUser
{
    public function __construct(private readonly Authenticator $authenticator) {}

    /**
     * @throws Unauthenticated when the request has no authenticated user
     */
    public function execute(): AuthenticatedUser
    {
        return $this->authenticator->currentUser() ?? throw new Unauthenticated;
    }
}
