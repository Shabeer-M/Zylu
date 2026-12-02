<?php

namespace Tests\Feature\Configuration;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * TRUSTED_PROXIES: behind a managed host's proxy the login throttle and HTTPS detection must see
 * the real client, and without the setting forwarded headers must be ignored (spoofing).
 */
class TrustedProxiesTest extends TestCase
{
    protected function tearDown(): void
    {
        putenv('TRUSTED_PROXIES');
        unset($_ENV['TRUSTED_PROXIES'], $_SERVER['TRUSTED_PROXIES']);

        parent::tearDown();
    }

    private function probe(): void
    {
        Route::get('/api/_probe', fn (Request $request) => response()->json(['ip' => $request->ip(), 'secure' => $request->isSecure()]));
    }

    /**
     * @return array<string, string>
     */
    private function forwarded(): array
    {
        return ['X-Forwarded-For' => '203.0.113.9', 'X-Forwarded-Proto' => 'https', 'X-Forwarded-Host' => 'app.example.com'];
    }

    #[Test]
    public function forwarded_headers_are_ignored_when_no_proxy_is_trusted(): void
    {
        $this->probe();

        $this->withServerVariables(['REMOTE_ADDR' => '10.0.0.5'])->withHeaders($this->forwarded())->getJson('/api/_probe')
            ->assertOk()->assertJson(['ip' => '10.0.0.5', 'secure' => false]);
    }

    #[Test]
    public function forwarded_headers_are_honoured_when_the_proxy_is_trusted(): void
    {
        putenv('TRUSTED_PROXIES=*');
        $_ENV['TRUSTED_PROXIES'] = '*';
        $this->refreshApplication();
        $this->probe();

        $this->withServerVariables(['REMOTE_ADDR' => '10.0.0.5'])->withHeaders($this->forwarded())->getJson('/api/_probe')
            ->assertOk()->assertJson(['ip' => '203.0.113.9', 'secure' => true]);
    }

    #[Test]
    public function only_the_listed_proxies_are_trusted(): void
    {
        putenv('TRUSTED_PROXIES=10.0.0.5, 10.0.0.6');
        $_ENV['TRUSTED_PROXIES'] = '10.0.0.5, 10.0.0.6';
        $this->refreshApplication();
        $this->probe();

        $this->withServerVariables(['REMOTE_ADDR' => '10.0.0.5'])->withHeaders($this->forwarded())->getJson('/api/_probe')->assertJson(['ip' => '203.0.113.9']);
        $this->withServerVariables(['REMOTE_ADDR' => '198.51.100.1'])->withHeaders($this->forwarded())->getJson('/api/_probe')->assertJson(['ip' => '198.51.100.1']);
    }
}
