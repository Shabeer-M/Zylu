<?php

namespace Tests\Feature\Api\V1\Auth;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Mockery;
use PHPUnit\Framework\Attributes\Test;

/**
 * M4 decisions C and C1 (API_SPECIFICATION §4.1/§8, AC-13): at most 5 FAILED logins per normalised
 * email + IP in a 60-second fixed window; the next attempt gets 429 with Retry-After without any
 * credential check; a successful login never counts and clears the counter.
 */
class LoginRateLimitTest extends AuthFeatureTestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        $this->freezeSecond();
        $this->createAdmin();
    }

    #[Test]
    public function the_sixth_failed_attempt_returns_429_with_retry_after(): void
    {
        $this->failFiveLogins();

        $response = $this->tokenLogin(password: 'Wrong-Password-6')->assertTooManyRequests();

        $response->assertExactJson(['message' => 'Too many requests. Please try again later.', 'code' => 'TOO_MANY_REQUESTS']);
        $this->assertSame('60', $response->headers->get('Retry-After'));
    }

    #[Test]
    public function once_blocked_even_the_correct_password_is_refused_without_checking_credentials(): void
    {
        $this->failFiveLogins();
        $hashes = $this->countHashChecks();

        $correct = $this->tokenLogin()->assertTooManyRequests();
        $wrong = $this->tokenLogin(password: 'Wrong-Password-7')->assertTooManyRequests();

        $this->assertSame(0, $hashes->checks, 'Credentials are not verified while blocked.');
        $this->assertSame($wrong->json(), $correct->json(), 'The response reveals nothing about the password.');
        $this->assertSame(0, DB::table('personal_access_tokens')->count());
    }

    #[Test]
    public function unknown_email_failures_count_like_wrong_passwords(): void
    {
        $this->failFiveLogins(email: 'nobody@example.com');

        $this->tokenLogin(email: 'nobody@example.com', password: 'x')->assertTooManyRequests();
    }

    #[Test]
    public function successful_logins_never_count(): void
    {
        for ($login = 1; $login <= 10; $login++) {
            $this->tokenLogin(device: "device-{$login}")->assertOk();
        }
    }

    #[Test]
    public function a_successful_login_clears_earlier_failures(): void
    {
        $this->failLogins(4);
        $this->tokenLogin()->assertOk();

        $this->failFiveLogins();

        $this->tokenLogin(password: 'Wrong-Password-6')->assertTooManyRequests();
    }

    #[Test]
    public function the_email_is_normalised_so_case_variants_share_one_limit(): void
    {
        foreach (['admin@example.com', 'Admin@Example.com', 'ADMIN@EXAMPLE.COM', 'admin@EXAMPLE.com', ' admin@example.com '] as $variant) {
            $this->tokenLogin(email: $variant, password: 'Wrong-Password-1')->assertUnauthorized();
        }

        $this->tokenLogin(email: 'aDmIn@example.com', password: 'Wrong-Password-1')->assertTooManyRequests();
    }

    #[Test]
    public function another_ip_has_its_own_limit(): void
    {
        $this->failFiveLogins(ip: '203.0.113.7');

        $this->tokenLogin(password: 'Wrong-Password-6', ip: '198.51.100.20')->assertUnauthorized();
        $this->tokenLogin(ip: '198.51.100.20')->assertOk();
        $this->tokenLogin(ip: '203.0.113.7')->assertTooManyRequests();
    }

    #[Test]
    public function another_email_from_the_same_ip_has_its_own_limit(): void
    {
        $this->failFiveLogins();

        $this->tokenLogin(email: 'other@example.com', password: 'Wrong-Password-6')->assertUnauthorized();
    }

    #[Test]
    public function retry_after_counts_down_and_the_window_expires(): void
    {
        $this->failFiveLogins();

        $this->travel(20)->seconds();
        $this->assertSame('40', $this->tokenLogin()->assertTooManyRequests()->headers->get('Retry-After'));

        $this->travel(40)->seconds();
        $this->tokenLogin(password: 'Wrong-Password-1')->assertUnauthorized();
        $this->failLogins(4);
        $this->tokenLogin(password: 'Wrong-Password-6')->assertTooManyRequests();
    }

    #[Test]
    public function validation_failures_do_not_count(): void
    {
        for ($attempt = 1; $attempt <= 10; $attempt++) {
            $this->postJson(self::LOGIN, ['email' => 'admin@example.com', 'device_name' => 'pixel-8'])->assertUnprocessable();
        }

        $this->failFiveLogins();
    }

    #[Test]
    public function a_throttled_attempt_is_logged_without_the_email_or_password(): void
    {
        $this->failFiveLogins();
        $log = Log::spy();

        $this->tokenLogin(password: 'Wrong-Password-6')->assertTooManyRequests();

        $log->shouldHaveReceived('warning')->once()->with('Login throttled.', Mockery::on(
            fn (array $context): bool => $context === ['key' => 'login:'.hash('sha256', 'admin@example.com').'|203.0.113.7'],
        ));
    }

    private function failFiveLogins(string $email = 'admin@example.com', string $ip = '203.0.113.7'): void
    {
        $this->failLogins(5, $email, $ip);
    }

    private function failLogins(int $times, string $email = 'admin@example.com', string $ip = '203.0.113.7'): void
    {
        for ($attempt = 1; $attempt <= $times; $attempt++) {
            $this->tokenLogin(email: $email, password: "Wrong-Password-{$attempt}", ip: $ip)->assertUnauthorized();
        }
    }
}
