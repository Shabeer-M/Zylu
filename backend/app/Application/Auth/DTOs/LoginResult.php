<?php

declare(strict_types=1);

namespace App\Application\Auth\DTOs;

final readonly class LoginResult
{
    /**
     * @param  IssuedToken|null  $token  null in session mode, always set in token mode
     */
    public function __construct(
        public AuthenticatedUser $user,
        public ?IssuedToken $token,
    ) {}
}
