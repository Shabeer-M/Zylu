<?php

namespace Tests\Unit\Application\Auth;

use App\Application\Auth\DTOs\AuthenticatedUser;
use App\Application\Auth\Exceptions\Unauthenticated;
use App\Application\Auth\UseCases\GetCurrentUser;
use App\Application\Auth\UseCases\Logout;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;
use Tests\Support\Auth\FakeAuthenticator;

class LogoutAndCurrentUserTest extends TestCase
{
    #[Test]
    public function logout_revokes_the_current_credential(): void
    {
        $authenticator = $this->authenticator();

        (new Logout($authenticator))->execute();

        $this->assertSame(['revokeCurrent'], $authenticator->calls);
    }

    #[Test]
    public function the_current_user_is_returned(): void
    {
        $authenticator = $this->authenticator();
        $authenticator->current = new AuthenticatedUser(1, 'HR Admin', 'admin@example.com');

        $this->assertSame($authenticator->current, (new GetCurrentUser($authenticator))->execute());
    }

    #[Test]
    public function no_current_user_is_unauthenticated(): void
    {
        $this->expectException(Unauthenticated::class);

        (new GetCurrentUser($this->authenticator()))->execute();
    }

    private function authenticator(): FakeAuthenticator
    {
        return new FakeAuthenticator(new AuthenticatedUser(1, 'HR Admin', 'admin@example.com'), 'irrelevant');
    }
}
