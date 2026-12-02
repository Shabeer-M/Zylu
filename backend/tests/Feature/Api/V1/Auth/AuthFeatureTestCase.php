<?php

namespace Tests\Feature\Api\V1\Auth;

use App\Infrastructure\Persistence\Models\User;
use Illuminate\Contracts\Hashing\Hasher;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Testing\TestResponse;
use Symfony\Component\HttpFoundation\Response;
use Tests\Support\Auth\CountingHasher;
use Tests\TestCase;

abstract class AuthFeatureTestCase extends TestCase
{
    use RefreshDatabase;

    protected const PASSWORD = 'Correct-Horse-Battery-42';

    protected const LOGIN = '/api/v1/auth/login';

    protected function createAdmin(string $email = 'admin@example.com'): User
    {
        return User::factory()->create(['name' => 'HR Admin', 'email' => $email, 'password' => self::PASSWORD]);
    }

    /**
     * Token-mode login (no stateful Origin).
     *
     * @return TestResponse<Response>
     */
    protected function tokenLogin(string $email = 'admin@example.com', string $password = self::PASSWORD, ?string $device = 'pixel-8', string $ip = '203.0.113.7'): TestResponse
    {
        $body = ['email' => $email, 'password' => $password];
        if ($device !== null) {
            $body['device_name'] = $device;
        }

        return $this->withServerVariables(['REMOTE_ADDR' => $ip])->postJson(self::LOGIN, $body);
    }

    /** Forget cached guards so the next request authenticates from scratch (TESTING_STRATEGY §5.5). */
    protected function freshRequest(): static
    {
        $this->app['auth']->forgetGuards();

        return $this;
    }

    /** Replaces the hasher with one that counts check() calls. */
    protected function countHashChecks(): CountingHasher
    {
        $hasher = new CountingHasher($this->app->make(Hasher::class));
        $this->app->instance(Hasher::class, $hasher);

        return $hasher;
    }
}
