<?php

namespace Tests\Support\Auth;

use App\Application\Auth\Contracts\Authenticator;
use App\Application\Auth\DTOs\AuthenticatedUser;
use App\Application\Auth\DTOs\IssuedToken;
use DateTimeImmutable;
use DateTimeZone;

/** In-memory Authenticator recording every call, for Application unit tests. */
final class FakeAuthenticator implements Authenticator
{
    /** @var list<string> */
    public array $calls = [];

    public ?AuthenticatedUser $current = null;

    public function __construct(
        private readonly AuthenticatedUser $user,
        private readonly string $password,
    ) {}

    public function verify(string $email, #[\SensitiveParameter] string $password): ?AuthenticatedUser
    {
        $this->calls[] = 'verify';

        return $email === $this->user->email && $password === $this->password ? $this->user : null;
    }

    public function issueToken(AuthenticatedUser $user, string $deviceName): IssuedToken
    {
        $this->calls[] = "issueToken:{$deviceName}";

        return new IssuedToken('1|plain', new DateTimeImmutable('2026-12-08T09:30:00', new DateTimeZone('UTC')));
    }

    public function startSession(AuthenticatedUser $user): void
    {
        $this->calls[] = 'startSession';
    }

    public function revokeCurrent(): void
    {
        $this->calls[] = 'revokeCurrent';
    }

    public function currentUser(): ?AuthenticatedUser
    {
        $this->calls[] = 'currentUser';

        return $this->current;
    }
}
