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

    #[Test]
    public function private_trusts_only_private_network_peers(): void
    {
        putenv('TRUSTED_PROXIES=private');
        $_ENV['TRUSTED_PROXIES'] = 'private';
        $this->refreshApplication();
        $this->probe();

        $this->withServerVariables(['REMOTE_ADDR' => '10.0.0.5'])->withHeaders($this->forwarded())->getJson('/api/_probe')
            ->assertJson(['ip' => '203.0.113.9', 'secure' => true]);
        $this->withServerVariables(['REMOTE_ADDR' => '192.168.1.4'])->withHeaders($this->forwarded())->getJson('/api/_probe')
            ->assertJson(['ip' => '203.0.113.9']);
        // A peer on the public internet is not a proxy: its forwarded headers are ignored.
        $this->withServerVariables(['REMOTE_ADDR' => '198.51.100.50'])->withHeaders($this->forwarded())->getJson('/api/_probe')
            ->assertJson(['ip' => '198.51.100.50']);
    }

    #[Test]
    public function a_client_supplied_forwarded_for_value_cannot_replace_the_address_the_proxy_appended(): void
    {
        putenv('TRUSTED_PROXIES=private');
        $_ENV['TRUSTED_PROXIES'] = 'private';
        $this->refreshApplication();
        $this->probe();

        // The client sent "198.51.100.77"; the proxy appended the address it actually saw.
        $this->withServerVariables(['REMOTE_ADDR' => '10.0.0.5'])->withHeaders(['X-Forwarded-For' => '198.51.100.77, 203.0.113.9'])->getJson('/api/_probe')
            ->assertJson(['ip' => '203.0.113.9']);
    }

    #[Test]
    public function the_explicit_remote_addr_keyword_and_a_cidr_list_are_supported(): void
    {
        putenv('TRUSTED_PROXIES=REMOTE_ADDR');
        $_ENV['TRUSTED_PROXIES'] = 'REMOTE_ADDR';
        $this->refreshApplication();
        $this->probe();
        $this->withServerVariables(['REMOTE_ADDR' => '198.51.100.50'])->withHeaders($this->forwarded())->getJson('/api/_probe')->assertJson(['ip' => '203.0.113.9']);

        putenv('TRUSTED_PROXIES=10.1.0.0/16');
        $_ENV['TRUSTED_PROXIES'] = '10.1.0.0/16';
        $this->refreshApplication();
        $this->probe();
        $this->withServerVariables(['REMOTE_ADDR' => '10.1.2.3'])->withHeaders($this->forwarded())->getJson('/api/_probe')->assertJson(['ip' => '203.0.113.9']);
        $this->withServerVariables(['REMOTE_ADDR' => '10.2.2.3'])->withHeaders($this->forwarded())->getJson('/api/_probe')->assertJson(['ip' => '10.2.2.3']);
    }
}
