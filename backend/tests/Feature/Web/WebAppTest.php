<?php

namespace Tests\Feature\Web;

use Illuminate\Testing\TestResponse;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Symfony\Component\HttpFoundation\Response;
use Tests\TestCase;

/** The optional same-origin Flutter web app (config/web_app.php). */
class WebAppTest extends TestCase
{
    private string $outside;

    private string $directory;

    protected function setUp(): void
    {
        parent::setUp();

        // <tmp>/zylu-web-xxxx/{outside-secret.txt, build/...}: "outside" is next to, not inside, the build.
        $this->outside = sys_get_temp_dir().'/zylu-web-'.bin2hex(random_bytes(6));
        $this->directory = $this->outside.'/build';
        mkdir($this->directory.'/assets/fonts', 0777, true);
        mkdir($this->directory.'/canvaskit', 0777, true);
        mkdir($this->directory.'/.git', 0777, true);

        file_put_contents($this->outside.'/outside-secret.txt', 'OUTSIDE-SECRET');
        file_put_contents($this->directory.'/index.html', '<!doctype html><title>Zylu shell</title>');
        file_put_contents($this->directory.'/main.dart.js', 'console.log(1);');
        file_put_contents($this->directory.'/flutter_bootstrap.js', '// bootstrap');
        file_put_contents($this->directory.'/flutter_service_worker.js', '// sw');
        file_put_contents($this->directory.'/version.json', '{"version":"1"}');
        file_put_contents($this->directory.'/manifest.json', '{}');
        file_put_contents($this->directory.'/main.4f3a9c1b2d.js', '// hashed');
        file_put_contents($this->directory.'/assets/AssetManifest.json', '{}');
        file_put_contents($this->directory.'/assets/fonts/MaterialIcons-Regular.otf', 'FONT');
        file_put_contents($this->directory.'/canvaskit/canvaskit.wasm', "\0asm");
        file_put_contents($this->directory.'/.env', 'APP_KEY=base64:SECRET-IN-ENV');
        file_put_contents($this->directory.'/.htaccess', 'SECRET-HTACCESS');
        file_put_contents($this->directory.'/.git/config', 'SECRET-GIT');
        file_put_contents($this->directory.'/.hidden.js', 'SECRET-HIDDEN');
        symlink($this->outside.'/outside-secret.txt', $this->directory.'/linked-secret.txt');
        symlink($this->outside, $this->directory.'/linked-dir');
    }

    protected function tearDown(): void
    {
        foreach ([$this->directory.'/linked-secret.txt', $this->directory.'/linked-dir'] as $link) {
            if (is_link($link)) {
                unlink($link);
            }
        }
        $this->removeTree($this->outside);

        parent::tearDown();
    }

    private function removeTree(string $path): void
    {
        foreach (new \FilesystemIterator($path, \FilesystemIterator::SKIP_DOTS) as $entry) {
            $entry->isDir() && ! $entry->isLink() ? $this->removeTree($entry->getPathname()) : unlink($entry->getPathname());
        }
        rmdir($path);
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

    /**
     * @param  TestResponse<Response>  $response
     */
    private function assertNoSecretLeaked(TestResponse $response, string $uri): void
    {
        $body = $response->baseResponse instanceof BinaryFileResponse ? $this->served($response) : (string) $response->getContent();

        foreach (['OUTSIDE-SECRET', 'SECRET-IN-ENV', 'SECRET-HTACCESS', 'SECRET-GIT', 'SECRET-HIDDEN'] as $secret) {
            $this->assertStringNotContainsString($secret, $body, "{$uri} leaked {$secret}");
        }
    }

    #[Test]
    public function without_a_configured_path_nothing_changes(): void
    {
        $this->get('/employees/5')->assertNotFound();
        $this->getJson('/api/v1/unknown')->assertNotFound()->assertJsonPath('code', 'NOT_FOUND');
    }

    #[Test]
    public function the_app_shell_is_served_for_every_deep_link(): void
    {
        config(['web_app.path' => $this->directory]);

        foreach (['/', '/dashboard', '/employees/5/edit', '/login', '/departments', '/some/unknown/client/route'] as $uri) {
            $response = $this->get($uri)->assertOk();
            $this->assertStringContainsString('Zylu shell', $this->served($response), $uri);
            $this->assertStringStartsWith('text/html', (string) $response->headers->get('Content-Type'));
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
        $this->assertSame('application/wasm', $this->get('/canvaskit/canvaskit.wasm')->assertOk()->headers->get('Content-Type'));
        $this->assertSame('FONT', $this->served($this->get('/assets/fonts/MaterialIcons-Regular.otf')->assertOk()));
    }

    /**
     * @return array<string, array{0: string}>
     */
    public static function hiddenPaths(): array
    {
        return [
            'env' => ['/.env'],
            'git directory' => ['/.git/config'],
            'htaccess' => ['/.htaccess'],
            'hidden js' => ['/.hidden.js'],
            'hidden segment deeper' => ['/assets/.env'],
            'encoded dot' => ['/%2eenv'],
            'encoded dot in segment' => ['/.%67it/config'],
            'well-known is not special' => ['/.well-known/anything'],
        ];
    }

    #[Test]
    #[DataProvider('hiddenPaths')]
    public function dotfiles_are_never_served_and_are_not_answered_with_the_shell(string $uri): void
    {
        config(['web_app.path' => $this->directory]);

        $response = $this->get($uri)->assertNotFound();
        $this->assertNoSecretLeaked($response, $uri);
    }

    /**
     * @return array<string, array{0: string}>
     */
    public static function escapes(): array
    {
        return [
            'dot-dot' => ['/../outside-secret.txt'],
            'encoded slash' => ['/..%2foutside-secret.txt'],
            'encoded dot-dot' => ['/%2e%2e/outside-secret.txt'],
            'nested dot-dot' => ['/assets/../../outside-secret.txt'],
            'symlinked file' => ['/linked-secret.txt'],
            'file through a symlinked directory' => ['/linked-dir/outside-secret.txt'],
        ];
    }

    #[Test]
    #[DataProvider('escapes')]
    public function traversal_and_symlink_escapes_cannot_read_files_outside_the_build(string $uri): void
    {
        config(['web_app.path' => $this->directory]);

        $response = $this->get($uri);

        $this->assertContains($response->getStatusCode(), [200, 404], $uri);
        $this->assertNoSecretLeaked($response, $uri);
    }

    #[Test]
    public function a_symlink_that_leaves_the_build_directory_is_refused_outright(): void
    {
        config(['web_app.path' => $this->directory]);

        $this->get('/linked-secret.txt')->assertNotFound();
        $this->get('/linked-dir/outside-secret.txt')->assertNotFound();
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
    public function a_missing_index_is_a_404_not_an_error(): void
    {
        config(['web_app.path' => $this->directory.'/does-not-exist']);

        $this->get('/dashboard')->assertNotFound();
    }

    /**
     * @return array<string, array{0: string}>
     */
    public static function entryPoints(): array
    {
        return [
            'index.html' => ['/index.html'],
            'the shell for a deep link' => ['/employees/5'],
            'bootstrap' => ['/flutter_bootstrap.js'],
            'service worker' => ['/flutter_service_worker.js'],
            'version' => ['/version.json'],
            'manifest' => ['/manifest.json'],
        ];
    }

    #[Test]
    #[DataProvider('entryPoints')]
    public function entry_points_are_revalidated_on_every_use_so_a_new_release_is_picked_up(string $uri): void
    {
        config(['web_app.path' => $this->directory]);

        $cache = (string) $this->get($uri)->assertOk()->headers->get('Cache-Control');

        $this->assertStringContainsString('no-cache', $cache, $uri);
        $this->assertStringNotContainsString('max-age=3600', $cache);
        $this->assertStringNotContainsString('immutable', $cache);
    }

    #[Test]
    public function content_hashed_files_are_cached_for_a_year_and_marked_immutable(): void
    {
        config(['web_app.path' => $this->directory]);

        $cache = (string) $this->get('/main.4f3a9c1b2d.js')->assertOk()->headers->get('Cache-Control');

        $this->assertStringContainsString('max-age=31536000', $cache);
        $this->assertStringContainsString('immutable', $cache);
        $this->assertStringContainsString('public', $cache);
    }

    #[Test]
    public function unhashed_files_are_revalidated_not_cached_blindly(): void
    {
        config(['web_app.path' => $this->directory]);

        foreach (['/main.dart.js', '/assets/AssetManifest.json', '/canvaskit/canvaskit.wasm'] as $uri) {
            $cache = (string) $this->get($uri)->assertOk()->headers->get('Cache-Control');
            $this->assertStringContainsString('no-cache', $cache, $uri);
            $this->assertStringNotContainsString('immutable', $cache, $uri);
        }
    }

    #[Test]
    public function an_unchanged_file_answers_304_to_a_conditional_request(): void
    {
        config(['web_app.path' => $this->directory]);
        $etag = (string) $this->get('/main.dart.js')->assertOk()->headers->get('ETag');
        $this->assertNotSame('', $etag);

        $this->get('/main.dart.js', ['If-None-Match' => $etag])->assertStatus(304);

        file_put_contents($this->directory.'/main.dart.js', 'console.log(2); // a new release');
        $changed = $this->get('/main.dart.js', ['If-None-Match' => $etag])->assertOk();
        $this->assertNotSame($etag, $changed->headers->get('ETag'), 'a changed file must not be answered from the old ETag');
    }
}
