<?php

namespace Tests\Feature\Api\V1\Auth;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Mockery;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;

/**
 * API_SPECIFICATION §4.1–§4.3, token mode (mobile): AC-10, AC-11, AC-12, AC-15, AC-16.
 */
class TokenAuthenticationTest extends AuthFeatureTestCase
{
    #[Test]
    public function a_token_login_returns_the_user_and_a_bearer_token(): void
    {
        $admin = $this->createAdmin();

        $response = $this->tokenLogin()->assertOk();

        $response->assertExactJsonStructure(['data' => ['user' => ['id', 'name', 'email'], 'token' => ['type', 'access_token', 'expires_at']]]);
        $response->assertJsonPath('data.user', ['id' => $admin->id, 'name' => 'HR Admin', 'email' => 'admin@example.com']);
        $response->assertJsonPath('data.token.type', 'Bearer');
        $this->assertMatchesRegularExpression('/^\d+\|\S{40,}$/', (string) $response->json('data.token.access_token'));
        $this->assertSame(1, DB::table('personal_access_tokens')->where('name', 'pixel-8')->count());
        $this->assertStringNotContainsString(self::PASSWORD, (string) $response->getContent());
    }

    #[Test]
    public function wrong_password_and_unknown_email_get_identical_generic_responses_and_both_check_a_hash(): void
    {
        $this->createAdmin();
        $hashes = $this->countHashChecks();

        $wrongPassword = $this->tokenLogin(password: 'Wrong-Password-1')->assertUnauthorized();
        $this->assertSame(1, $hashes->checks);
        $unknownEmail = $this->tokenLogin(email: 'nobody@example.com')->assertUnauthorized();
        $this->assertSame(2, $hashes->checks, 'An unknown email still costs one hash check.');

        $this->assertSame(['message' => 'The provided credentials are incorrect.', 'code' => 'INVALID_CREDENTIALS'], $wrongPassword->json());
        $this->assertSame($wrongPassword->json(), $unknownEmail->json());
        $this->assertSame(0, DB::table('personal_access_tokens')->count());
    }

    #[Test]
    public function a_failed_login_is_logged_with_an_email_hash_and_ip_only(): void
    {
        $this->createAdmin();
        $log = Log::spy();

        $this->tokenLogin(email: 'Admin@Example.com', password: 'Wrong-Password-1')->assertUnauthorized();

        $log->shouldHaveReceived('warning')->once()->with('Login failed.', Mockery::on(function (array $context): bool {
            $flat = json_encode($context, JSON_THROW_ON_ERROR);

            return $context === ['email_hash' => hash('sha256', 'admin@example.com'), 'ip' => '203.0.113.7']
                && ! str_contains(strtolower($flat), 'admin@example.com')
                && ! str_contains($flat, 'Wrong-Password-1');
        }));
    }

    #[Test]
    public function token_mode_requires_a_device_name_and_creates_no_token_without_it(): void
    {
        $this->createAdmin();

        $this->tokenLogin(device: null)
            ->assertUnprocessable()
            ->assertJsonPath('code', 'VALIDATION_FAILED')
            ->assertJsonValidationErrors(['device_name']);

        $this->assertSame(0, DB::table('personal_access_tokens')->count());
    }

    /**
     * @return array<string, array{0: array<string, mixed>, 1: string}>
     */
    public static function invalidBodies(): array
    {
        $valid = ['email' => 'admin@example.com', 'password' => self::PASSWORD, 'device_name' => 'pixel-8'];

        return [
            'email missing' => [array_diff_key($valid, ['email' => 1]), 'email'],
            'email invalid' => [['email' => 'not-an-email'] + $valid, 'email'],
            'email too long' => [['email' => str_repeat('a', 250).'@example.com'] + $valid, 'email'],
            'password missing' => [array_diff_key($valid, ['password' => 1]), 'password'],
            'password too long' => [['password' => str_repeat('p', 256)] + $valid, 'password'],
            'password not a string' => [['password' => ['x']] + $valid, 'password'],
            'device_name too long' => [['device_name' => str_repeat('d', 101)] + $valid, 'device_name'],
        ];
    }

    /**
     * @param  array<string, mixed>  $body
     */
    #[Test]
    #[DataProvider('invalidBodies')]
    public function invalid_login_bodies_return_422_under_the_right_key(array $body, string $field): void
    {
        $this->postJson(self::LOGIN, $body)->assertUnprocessable()->assertJsonValidationErrors([$field]);
    }

    #[Test]
    public function me_returns_the_authenticated_user_for_a_bearer_token(): void
    {
        $admin = $this->createAdmin();
        $token = (string) $this->tokenLogin()->json('data.token.access_token');

        $this->freshRequest()->withToken($token)->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertExactJson(['data' => ['id' => $admin->id, 'name' => 'HR Admin', 'email' => 'admin@example.com']]);
    }

    /**
     * @return array<string, array{0: string, 1: string}>
     */
    public static function protectedRoutes(): array
    {
        return ['me' => ['GET', '/api/v1/auth/me'], 'logout' => ['POST', '/api/v1/auth/logout']];
    }

    #[Test]
    #[DataProvider('protectedRoutes')]
    public function protected_auth_routes_reject_missing_or_invalid_credentials(string $method, string $uri): void
    {
        $this->json($method, $uri)->assertUnauthorized()->assertExactJson(['message' => 'Unauthenticated.', 'code' => 'UNAUTHENTICATED']);
        $this->freshRequest()->withToken('999|not-a-real-token')->json($method, $uri)->assertUnauthorized()->assertJsonPath('code', 'UNAUTHENTICATED');
    }

    #[Test]
    public function logout_revokes_only_the_current_token(): void
    {
        $this->createAdmin();
        $phone = (string) $this->tokenLogin(device: 'phone')->json('data.token.access_token');
        $tablet = (string) $this->tokenLogin(device: 'tablet')->json('data.token.access_token');

        $this->freshRequest()->withToken($phone)->postJson('/api/v1/auth/logout')->assertNoContent();

        $this->assertSame(['tablet'], DB::table('personal_access_tokens')->pluck('name')->all());
        $this->freshRequest()->withToken($phone)->getJson('/api/v1/auth/me')->assertUnauthorized()->assertJsonPath('code', 'UNAUTHENTICATED');
        $this->freshRequest()->withToken($tablet)->getJson('/api/v1/auth/me')->assertOk();
    }

    #[Test]
    public function re_login_with_the_same_device_name_replaces_the_previous_token(): void
    {
        $this->createAdmin();
        $first = (string) $this->tokenLogin(device: 'pixel-8')->json('data.token.access_token');
        $second = (string) $this->tokenLogin(device: 'pixel-8')->json('data.token.access_token');

        $this->assertSame(1, DB::table('personal_access_tokens')->count());
        $this->freshRequest()->withToken($first)->getJson('/api/v1/auth/me')->assertUnauthorized();
        $this->freshRequest()->withToken($second)->getJson('/api/v1/auth/me')->assertOk();
    }

    #[Test]
    public function there_is_no_registration_endpoint(): void
    {
        $this->postJson('/api/v1/auth/register', ['email' => 'new@example.com', 'password' => self::PASSWORD])
            ->assertNotFound()
            ->assertJsonPath('code', 'NOT_FOUND');
    }
}
