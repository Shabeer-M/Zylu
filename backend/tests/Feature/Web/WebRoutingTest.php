<?php

namespace Tests\Feature\Web;

use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * The SPA catch-all (GET only) must not change how anything else answers: unknown paths and
 * unsupported verbs are 404, real routes keep their own statuses.
 */
class WebRoutingTest extends TestCase
{
    private string $directory;

    protected function setUp(): void
    {
        parent::setUp();

        $this->directory = sys_get_temp_dir().'/zylu-routing-'.bin2hex(random_bytes(6));
        mkdir($this->directory, 0777, true);
        file_put_contents($this->directory.'/index.html', '<!doctype html><title>Zylu shell</title>');
    }

    protected function tearDown(): void
    {
        @unlink($this->directory.'/index.html');
        @rmdir($this->directory);

        parent::tearDown();
    }

    /**
     * @return array<string, array{0: bool}>
     */
    public static function withAndWithoutTheWebApp(): array
    {
        return ['web app disabled' => [false], 'web app enabled' => [true]];
    }

    #[Test]
    #[DataProvider('withAndWithoutTheWebApp')]
    public function unknown_non_api_posts_are_404_not_405(bool $enabled): void
    {
        config(['web_app.path' => $enabled ? $this->directory : null]);

        foreach (['POST', 'PUT', 'PATCH', 'DELETE'] as $method) {
            $this->call($method, '/foo')->assertNotFound();
            $this->call($method, '/dashboard')->assertNotFound();
            $this->call($method, '/employees/5/edit')->assertNotFound();
        }
        $this->postJson('/foo')->assertNotFound()->assertJsonPath('code', 'NOT_FOUND');
    }

    #[Test]
    #[DataProvider('withAndWithoutTheWebApp')]
    public function unknown_get_routes_are_404_when_disabled_and_the_shell_when_enabled(bool $enabled): void
    {
        config(['web_app.path' => $enabled ? $this->directory : null]);

        $enabled ? $this->get('/foo')->assertOk() : $this->get('/foo')->assertNotFound();
    }

    #[Test]
    #[DataProvider('withAndWithoutTheWebApp')]
    public function unknown_api_routes_keep_the_json_not_found_envelope(bool $enabled): void
    {
        config(['web_app.path' => $enabled ? $this->directory : null]);

        $this->getJson('/api/v1/unknown')->assertNotFound()->assertExactJson(['message' => 'The requested resource was not found.', 'code' => 'NOT_FOUND']);
        $this->postJson('/api/v1/auth/register')->assertNotFound()->assertJsonPath('code', 'NOT_FOUND');
        $this->postJson('/api/anything')->assertNotFound();
    }

    #[Test]
    #[DataProvider('withAndWithoutTheWebApp')]
    public function existing_routes_keep_their_own_statuses(bool $enabled): void
    {
        config(['web_app.path' => $enabled ? $this->directory : null]);

        $this->getJson('/api/v1/employees')->assertUnauthorized()->assertJsonPath('code', 'UNAUTHENTICATED');
        $this->getJson('/api/v1/dashboard/summary')->assertUnauthorized();
        $this->deleteJson('/api/v1/employees/1')->assertUnauthorized();
        $this->getJson('/api/v1/auth/login')->assertStatus(405)->assertJsonPath('code', 'METHOD_NOT_ALLOWED');
        $this->get('/up')->assertOk();
        $this->postJson('/up')->assertStatus(405);
        $this->get('/api/documentation')->assertOk();
        $this->get('/api/openapi.json')->assertOk();
        $this->get('/sanctum/csrf-cookie')->assertNoContent();
    }

    #[Test]
    public function flutter_deep_links_are_the_app_shell_over_get_and_head(): void
    {
        config(['web_app.path' => $this->directory]);

        foreach (['/', '/login', '/dashboard', '/employees', '/employees/new', '/employees/5', '/employees/5/edit', '/departments', '/api-docs', '/profile'] as $uri) {
            $this->get($uri)->assertOk();
            $this->call('HEAD', $uri)->assertOk();
        }
    }
}
