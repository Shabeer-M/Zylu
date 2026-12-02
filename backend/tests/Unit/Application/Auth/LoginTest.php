<?php

namespace Tests\Unit\Application\Auth;

use App\Application\Auth\DTOs\AuthenticatedUser;
use App\Application\Auth\DTOs\AuthMode;
use App\Application\Auth\DTOs\Credentials;
use App\Application\Auth\DTOs\LoginThrottleKey;
use App\Application\Auth\Exceptions\InvalidCredentials;
use App\Application\Auth\Exceptions\TooManyLoginAttempts;
use App\Application\Auth\UseCases\Login;
use InvalidArgumentException;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;
use Tests\Support\Auth\FakeAuthenticator;
use Tests\Support\Auth\FakeLoginAttemptLimiter;

class LoginTest extends TestCase
{
    private const PASSWORD = 'Correct-Horse-Battery-42';

    private FakeAuthenticator $authenticator;

    private FakeLoginAttemptLimiter $limiter;

    private Login $login;

    protected function setUp(): void
    {
        $this->authenticator = new FakeAuthenticator(new AuthenticatedUser(1, 'HR Admin', 'admin@example.com'), self::PASSWORD);
        $this->limiter = new FakeLoginAttemptLimiter;
        $this->login = new Login($this->authenticator, $this->limiter);
    }

    #[Test]
    public function token_mode_issues_a_token_for_the_device_and_starts_no_session(): void
    {
        $result = $this->login->execute($this->credentials(self::PASSWORD), AuthMode::Token, 'pixel-8');

        $this->assertSame(1, $result->user->id);
        $this->assertNotNull($result->token);
        $this->assertSame(['verify', 'issueToken:pixel-8'], $this->authenticator->calls);
    }

    #[Test]
    public function session_mode_starts_a_session_and_never_issues_a_token_even_with_a_device_name(): void
    {
        $result = $this->login->execute($this->credentials(self::PASSWORD), AuthMode::Session, 'sent-anyway');

        $this->assertNull($result->token);
        $this->assertSame(['verify', 'startSession'], $this->authenticator->calls);
    }

    #[Test]
    public function token_mode_without_a_device_name_is_a_programming_error(): void
    {
        $this->expectException(InvalidArgumentException::class);

        $this->login->execute($this->credentials(self::PASSWORD), AuthMode::Token, null);
    }

    #[Test]
    public function wrong_credentials_throw_the_generic_exception_and_keep_the_attempt_counted(): void
    {
        try {
            $this->login->execute($this->credentials('wrong-password'), AuthMode::Token, 'pixel-8');
            $this->fail('Wrong credentials were accepted.');
        } catch (InvalidCredentials) {
            $this->assertSame(['verify'], $this->authenticator->calls, 'No token or session for a failure.');
            $this->assertSame(['reserve:5:60'], $this->limiter->calls, 'A failure is never cleared.');
            $this->assertSame([1], array_values($this->limiter->attempts));
        }
    }

    #[Test]
    public function the_attempt_is_reserved_before_credentials_are_checked(): void
    {
        $this->limiter->attempts[$this->key()] = Login::MAX_FAILED_ATTEMPTS;

        try {
            $this->login->execute($this->credentials(self::PASSWORD), AuthMode::Token, 'pixel-8');
            $this->fail('A blocked login was processed.');
        } catch (TooManyLoginAttempts $exception) {
            $this->assertSame(42, $exception->retryAfterSeconds);
            $this->assertSame([], $this->authenticator->calls, 'Credentials are not checked, even when correct.');
        }
    }

    #[Test]
    public function a_successful_login_clears_earlier_failures_for_the_same_key(): void
    {
        $this->limiter->attempts[$this->key()] = 4;

        $this->login->execute($this->credentials(self::PASSWORD), AuthMode::Token, 'pixel-8');

        $this->assertSame(['reserve:5:60', 'clear'], $this->limiter->calls);
        $this->assertArrayNotHasKey($this->key(), $this->limiter->attempts);
    }

    #[Test]
    public function the_sixth_consecutive_failure_is_refused(): void
    {
        for ($attempt = 1; $attempt <= Login::MAX_FAILED_ATTEMPTS; $attempt++) {
            try {
                $this->login->execute($this->credentials('wrong'), AuthMode::Token, 'pixel-8');
            } catch (InvalidCredentials) {
                // expected
            }
        }

        $this->expectException(TooManyLoginAttempts::class);
        $this->login->execute($this->credentials('wrong'), AuthMode::Token, 'pixel-8');
    }

    private function credentials(string $password): Credentials
    {
        return new Credentials('admin@example.com', $password, '203.0.113.7');
    }

    private function key(): string
    {
        return LoginThrottleKey::for('admin@example.com', '203.0.113.7')->value;
    }
}
