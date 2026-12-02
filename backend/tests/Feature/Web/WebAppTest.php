<?php

namespace Tests\Feature\Web;

use Illuminate\Testing\TestResponse;
use PHPUnit\Framework\Attributes\Test;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Symfony\Component\HttpFoundation\Response;
use Tests\TestCase;

/** The optional same-origin Flutter web app (config/web_app.php). */
class WebAppTest extends TestCase
{
    private string $directory;

    protected function setUp(): void
    {
        parent::setUp();

        $this->directory = sys_get_temp_dir().'/zylu-web-app-'.bin2hex(random_bytes(6));
        mkdir($this->directory.'/assets', 0777, true);
        file_put_contents($this->directory.'/index.html', '<!doctype html><title>Zylu shell</title>');
        file_put_contents($this->directory.'/main.dart.js', 'console.log(1);');
        file_put_contents($this->directory.'/assets/AssetManifest.json', '{}');
        file_put_contents(dirname($this->directory).'/zylu-secret-outside.txt', 'outside');
    }

    protected function tearDown(): void
    {
        @unlink($this->directory.'/index.html');
        @unlink($this->directory.'/main.dart.js');
        @unlink($this->directory.'/assets/AssetManifest.json');
        @rmdir($this->directory.'/assets');
        @rmdir($this->directory);
        @unlink(dirname($this->directory).'/zylu-secret-outside.txt');

        parent::tearDown();
    }

    /**
     * @param  TestResponse<Response>  $response
     */
    private function served(TestResponse $response): string
    {
        $base = $response->baseResponse;
        $this->assertInstanceOf(BinaryFileResponse::class, $base);

        return (string) file_get_contents($base->getFile()->getPathname());
    }

    #[Test]
    public function without_a_configured_path_nothing_changes(): void
    {
        $this->get('/employees/5')->assertNotFound();
        $this->getJson('/api/v1/unknown')->assertNotFound()->assertJsonPath('code', 'NOT_FOUND');
    }

    #[Test]
    public function the_app_shell_is_served_for_every_deep_link_and_is_never_cached(): void
    {
        config(['web_app.path' => $this->directory]);

        foreach (['/', '/dashboard', '/employees/5/edit', '/login'] as $uri) {
            $response = $this->get($uri)->assertOk();
            $this->assertStringContainsString('Zylu shell', $this->served($response));
            $this->assertStringStartsWith('text/html', (string) $response->headers->get('Content-Type'));
            $this->assertStringContainsString('max-age=0', (string) $response->headers->get('Cache-Control'));
        }
    }

    #[Test]
    public function real_build_files_are_served_with_the_right_content_type(): void
    {
        config(['web_app.path' => $this->directory]);

        $js = $this->get('/main.dart.js')->assertOk();
        $this->assertStringStartsWith('application/javascript', (string) $js->headers->get('Content-Type'));
        $this->assertSame('console.log(1);', $this->served($js));

        $this->assertStringStartsWith('application/json', (string) $this->get('/assets/AssetManifest.json')->assertOk()->headers->get('Content-Type'));
    }

    #[Test]
    public function the_api_and_sanctum_are_never_answered_with_the_app_shell(): void
    {
        config(['web_app.path' => $this->directory]);

        $this->getJson('/api/v1/unknown')->assertNotFound()->assertJsonPath('code', 'NOT_FOUND');
        $this->get('/api/anything')->assertNotFound();
        $this->get('/sanctum/unknown')->assertNotFound();
        $this->get('/api/openapi.json')->assertOk()->assertJsonPath('info.title', 'Zylu Employee Management API');
    }

    #[Test]
    public function paths_cannot_escape_the_build_directory(): void
    {
        config(['web_app.path' => $this->directory]);

        foreach (['/..%2Fzylu-secret-outside.txt', '/../zylu-secret-outside.txt', '/assets/../../zylu-secret-outside.txt'] as $uri) {
            $response = $this->get($uri);
            if ($response->getStatusCode() === 200) {
                $this->assertStringNotContainsString('outside', $this->served($response), "{$uri} must fall back to the shell");
            }
        }
    }

    #[Test]
    public function a_missing_index_is_a_404_not_an_error(): void
    {
        config(['web_app.path' => $this->directory.'/does-not-exist']);

        $this->get('/dashboard')->assertNotFound();
    }
}
