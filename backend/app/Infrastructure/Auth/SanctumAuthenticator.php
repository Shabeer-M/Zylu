<?php

declare(strict_types=1);

namespace App\Infrastructure\Auth;

use App\Application\Auth\Contracts\Authenticator;
use App\Application\Auth\DTOs\AuthenticatedUser;
use App\Application\Auth\DTOs\IssuedToken;
use App\Infrastructure\Persistence\Models\User;
use DateTimeImmutable;
use DateTimeZone;
use Illuminate\Contracts\Auth\Factory as AuthFactory;
use Illuminate\Contracts\Config\Repository;
use Illuminate\Contracts\Hashing\Hasher;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;
use Laravel\Sanctum\PersonalAccessToken;
use Psr\Log\LoggerInterface;

/**
 * Sanctum implementation of the Authenticator port (ADR-003, SECURITY_DESIGN §2–§3). The only
 * place that knows about Sanctum tokens, the web session guard and the User model.
 *
 * Bound per resolution (not shared), so it always sees the current request.
 */
final class SanctumAuthenticator implements Authenticator
{
    /** Hash checked for unknown emails, so both failure paths cost one hash verification. */
    private static ?string $dummyHash = null;

    public function __construct(
        private readonly AuthFactory $auth,
        private readonly Hasher $hasher,
        private readonly Request $request,
        private readonly Repository $config,
        private readonly LoggerInterface $logger,
    ) {}

    public function verify(string $email, #[\SensitiveParameter] string $password): ?AuthenticatedUser
    {
        $user = User::query()->where('email', trim($email))->first();

        if ($user === null) {
            $this->hasher->check($password, self::$dummyHash ??= $this->hasher->make(Str::random(40)));
            $this->logFailure($email);

            return null;
        }

        if (! $this->hasher->check($password, $user->password)) {
            $this->logFailure($email);

            return null;
        }

        return $this->toDto($user);
    }

    public function issueToken(AuthenticatedUser $user, string $deviceName): IssuedToken
    {
        $model = User::query()->findOrFail($user->id);

        // One token per device: re-login with the same device_name replaces the previous token.
        $model->tokens()->where('name', $deviceName)->delete();

        // A technical instant in Infrastructure, not a business date (ADR-002 §9).
        $expiresAt = Carbon::now()->startOfSecond()->addMinutes((int) $this->config->get('auth_tokens.ttl_minutes'));
        $token = $model->createToken($deviceName, ['*'], $expiresAt);

        return new IssuedToken(
            $token->plainTextToken,
            DateTimeImmutable::createFromInterface($expiresAt)->setTimezone(new DateTimeZone('UTC')),
        );
    }

    public function startSession(AuthenticatedUser $user): void
    {
        // SessionGuard::login() calls session()->regenerate(true): new session ID, the pre-login
        // session destroyed, CSRF token rotated (verified in Laravel 13; asserted by the session tests).
        $this->auth->guard('web')->login(User::query()->findOrFail($user->id));
    }

    public function revokeCurrent(): void
    {
        $user = $this->request->user();
        $token = $user instanceof User ? $user->currentAccessToken() : null;

        if ($token instanceof PersonalAccessToken) {
            $token->delete();

            return;
        }

        // Cookie session (Sanctum TransientToken): log out, destroy the session, rotate the CSRF token.
        $this->auth->guard('web')->logout();

        if ($this->request->hasSession()) {
            $this->request->session()->invalidate();
            $this->request->session()->regenerateToken();
        }
    }

    public function currentUser(): ?AuthenticatedUser
    {
        $user = $this->request->user();

        return $user instanceof User ? $this->toDto($user) : null;
    }

    private function toDto(User $user): AuthenticatedUser
    {
        return new AuthenticatedUser((int) $user->getKey(), (string) $user->name, (string) $user->email);
    }

    /** Never logs the password or the plaintext email (SECURITY_DESIGN §3). */
    private function logFailure(string $email): void
    {
        $this->logger->warning('Login failed.', [
            'email_hash' => hash('sha256', mb_strtolower(trim($email))),
            'ip' => $this->request->ip(),
        ]);
    }
}
