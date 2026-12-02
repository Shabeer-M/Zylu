<?php

namespace Tests\Feature\Api\V1\Auth;

use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * SECURITY_DESIGN §7 / TESTING_STRATEGY §5.5: an exact-origin allow-list with credentials.
 * These verify browser behaviour only; CORS is not an access control.
 */
class CorsTest extends TestCase
{
    /**
     * @return array<string, array{0: string}>
     */
    public static function corsPaths(): array
    {
        return ['login' => ['/api/v1/auth/login'], 'csrf cookie' => ['/sanctum/csrf-cookie']];
    }

    #[Test]
    #[DataProvider('corsPaths')]
    public function a_preflight_from_the_allowed_origin_is_answered_with_credentials(string $path): void
    {
        $response = $this->call('OPTIONS', $path, server: $this->preflightHeaders('http://localhost:8080'));

        $response->assertNoContent();
        $this->assertSame('http://localhost:8080', $response->headers->get('Access-Control-Allow-Origin'));
        $this->assertSame('true', $response->headers->get('Access-Control-Allow-Credentials'));
        $this->assertStringContainsStringIgnoringCase('x-xsrf-token', (string) $response->headers->get('Access-Control-Allow-Headers'));
        $this->assertSame('600', $response->headers->get('Access-Control-Max-Age'));
    }

    #[Test]
    #[DataProvider('corsPaths')]
    public function a_preflight_from_another_origin_is_never_allowed(string $path): void
    {
        $response = $this->call('OPTIONS', $path, server: $this->preflightHeaders('https://evil.example'));

        // With a single allowed origin the CORS library always answers with that origin, so the
        // browser sees a mismatch and blocks the page; it never echoes the requester or "*".
        $allowOrigin = $response->headers->get('Access-Control-Allow-Origin');
        $this->assertNotSame('https://evil.example', $allowOrigin);
        $this->assertNotSame('*', $allowOrigin);
    }

    #[Test]
    public function the_configuration_never_allows_a_wildcard(): void
    {
        $this->assertSame(['http://localhost:8080'], config('cors.allowed_origins'));
        $this->assertTrue(config('cors.supports_credentials'));
        $this->assertSame([], config('cors.allowed_origins_patterns'));
    }

    /**
     * @return array<string, string>
     */
    private function preflightHeaders(string $origin): array
    {
        return [
            'HTTP_ORIGIN' => $origin,
            'HTTP_ACCESS_CONTROL_REQUEST_METHOD' => 'POST',
            'HTTP_ACCESS_CONTROL_REQUEST_HEADERS' => 'content-type,x-xsrf-token',
        ];
    }
}
