<?php

declare(strict_types=1);

namespace App\Application\Auth\Contracts;

use App\Application\Auth\DTOs\AuthenticatedUser;
use App\Application\Auth\DTOs\IssuedToken;

/**
 * Port for the authentication mechanism (ADR-003). Implemented in Infrastructure by
 * SanctumAuthenticator; nothing outside Infrastructure knows about Sanctum.
 */
interface Authenticator
{
    /** The user when the email and password match, otherwise null (never says which part failed). */
    public function verify(string $email, #[\SensitiveParameter] string $password): ?AuthenticatedUser;

    /** Replaces the user's token for this device name and issues a new one with the configured TTL. */
    public function issueToken(AuthenticatedUser $user, string $deviceName): IssuedToken;

    /** Logs the user into the current (stateful) session and regenerates the session ID. */
    public function startSession(AuthenticatedUser $user): void;

    /** Revokes the credential of the current request: the bearer token, or the web session. */
    public function revokeCurrent(): void;

    /** The user authenticated for the current request, if any. */
    public function currentUser(): ?AuthenticatedUser;
}
