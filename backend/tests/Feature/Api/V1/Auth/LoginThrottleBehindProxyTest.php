<?php

namespace Tests\Feature\Api\V1\Auth;

use Illuminate\Testing\TestResponse;
use PHPUnit\Framework\Attributes\Test;
use Symfony\Component\HttpFoundation\Response;

/**
 * The failed-login limit is per email + client IP. Behind the intended proxy (TRUSTED_PROXIES=private)
 * the client IP must be the real one, so one client's failures never lock out another, and a
 * client cannot dodge the limit by forging X-Forwarded-For.
 */
class LoginThrottleBehindProxyTest extends AuthFeatureTestCase
{
    protected function setUp(): void
    {
        putenv('TRUSTED_PROXIES=private');
        $_ENV['TRUSTED_PROXIES'] = 'private';

        parent::setUp();
    }

    protected function tearDown(): void
    {
        putenv('TRUSTED_PROXIES');
        unset($_ENV['TRUSTED_PROXIES'], $_SERVER['TRUSTED_PROXIES']);

        parent::tearDown();
    }

    /**
     * @param  array<string, string>  $headers
     * @return TestResponse<Response>
     */
    private function loginVia(string $peer, array $headers, string $password = 'Wrong-Password-1'): TestResponse
    {
        return $this->withServerVariables(['REMOTE_ADDR' => $peer])->withHeaders($headers)
            ->postJson(self::LOGIN, ['email' => 'admin@example.com', 'password' => $password, 'device_name' => 'pixel-8']);
    }

    #[Test]
    public function throttling_follows_the_real_client_behind_the_proxy_and_is_not_shared_between_clients(): void
    {
        $this->createAdmin();
        $clientA = ['X-Forwarded-For' => '203.0.113.9'];
        $clientB = ['X-Forwarded-For' => '203.0.113.10'];

        for ($i = 0; $i < 5; $i++) {
            $this->loginVia('10.0.0.5', $clientA)->assertUnauthorized();
        }

        $this->loginVia('10.0.0.5', $clientA)->assertStatus(429)->assertHeader('Retry-After');
        $this->loginVia('10.0.0.5', $clientB)->assertUnauthorized();
        // Even the right password from the blocked client is refused without being checked.
        $this->loginVia('10.0.0.5', $clientA, self::PASSWORD)->assertStatus(429);
    }

    #[Test]
    public function forging_the_leftmost_forwarded_address_does_not_evade_the_limit(): void
    {
        $this->createAdmin();

        for ($i = 0; $i < 5; $i++) {
            // The proxy appends the address it saw (203.0.113.9); the attacker prepends a fresh fake each time.
            $this->loginVia('10.0.0.5', ['X-Forwarded-For' => "198.51.100.{$i}, 203.0.113.9"])->assertUnauthorized();
        }

        $this->loginVia('10.0.0.5', ['X-Forwarded-For' => '198.51.100.99, 203.0.113.9'])->assertStatus(429);
    }

    #[Test]
    public function a_direct_public_peer_cannot_choose_its_own_ip_by_header(): void
    {
        $this->createAdmin();

        for ($i = 0; $i < 5; $i++) {
            $this->loginVia('198.51.100.50', ['X-Forwarded-For' => "203.0.113.{$i}"])->assertUnauthorized();
        }

        $this->loginVia('198.51.100.50', ['X-Forwarded-For' => '203.0.113.200'])->assertStatus(429);
    }
}
