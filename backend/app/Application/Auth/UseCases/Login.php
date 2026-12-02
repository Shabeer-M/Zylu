<?php

declare(strict_types=1);

namespace App\Application\Auth\UseCases;

use App\Application\Auth\Contracts\Authenticator;
use App\Application\Auth\Contracts\LoginAttemptLimiter;
use App\Application\Auth\DTOs\AuthMode;
use App\Application\Auth\DTOs\Credentials;
use App\Application\Auth\DTOs\LoginResult;
use App\Application\Auth\DTOs\LoginThrottleKey;
use App\Application\Auth\Exceptions\InvalidCredentials;
use App\Application\Auth\Exceptions\TooManyLoginAttempts;
use InvalidArgumentException;

/**
 * Administrator login (API_SPECIFICATION §4.1, SECURITY_DESIGN §2–§3).
 *
 * Failed-login limiting (M4 decisions C, C1): at most 5 FAILED attempts per normalised email + IP
 * in a 60-second fixed window. The attempt is reserved atomically BEFORE credentials are checked,
 * so once the limit is reached the next attempt is refused without verifying anything (a correct
 * password gets the same 429) and parallel requests cannot slip extra guesses through. A
 * successful login clears the counter, so successes never count.
 */
final class Login
{
    public const MAX_FAILED_ATTEMPTS = 5;

    public const DECAY_SECONDS = 60;

    public function __construct(
        private readonly Authenticator $authenticator,
        private readonly LoginAttemptLimiter $limiter,
    ) {}

    /**
     * @throws TooManyLoginAttempts when the failed-attempt limit is exhausted
     * @throws InvalidCredentials when the email or password is wrong
     */
    public function execute(Credentials $credentials, AuthMode $mode, ?string $deviceName = null): LoginResult
    {
        if ($mode === AuthMode::Token && ($deviceName === null || $deviceName === '')) {
            throw new InvalidArgumentException('Token-mode login requires a device name.');
        }

        $key = LoginThrottleKey::for($credentials->email, $credentials->clientIp)->value;

        $retryAfter = $this->limiter->reserve($key, self::MAX_FAILED_ATTEMPTS, self::DECAY_SECONDS);
        if ($retryAfter !== null) {
            throw new TooManyLoginAttempts($retryAfter);
        }

        $user = $this->authenticator->verify($credentials->email, $credentials->password)
            ?? throw new InvalidCredentials;

        $this->limiter->clear($key);

        if ($mode === AuthMode::Session) {
            $this->authenticator->startSession($user);

            return new LoginResult($user, null);
        }

        return new LoginResult($user, $this->authenticator->issueToken($user, (string) $deviceName));
    }
}
