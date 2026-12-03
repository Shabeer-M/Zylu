<?php

namespace Tests\Feature\Api\Documentation;

use Illuminate\Http\Request;
use Illuminate\Routing\Route as LaravelRoute;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Str;
use PHPUnit\Framework\Attributes\Test;
use Tests\Support\OpenApi\OpenApiDocument;
use Tests\TestCase;

/**
 * The OpenAPI document must describe the API that actually exists: every real route is documented,
 * nothing is documented that does not exist, security matches the middleware, and it holds no secrets.
 */
class OpenApiContractTest extends TestCase
{
    private OpenApiDocument $spec;

    protected function setUp(): void
    {
        parent::setUp();
        $this->spec = new OpenApiDocument;
    }

    /**
     * @return array<string, LaravelRoute>
     */
    private function apiRoutes(): array
    {
        $routes = [];
        foreach (Route::getRoutes()->getRoutes() as $route) {
            if (! str_starts_with($route->uri(), 'api/v1/')) {
                continue;
            }
            foreach (array_diff($route->methods(), ['HEAD']) as $method) {
                $path = '/'.substr($route->uri(), strlen('api/v1/'));
                $routes[strtolower($method).' '.$path] = $route;
            }
        }

        return $routes;
    }

    /**
     * @return array<string, array<string, mixed>> keyed "method /path"
     */
    private function documentedOperations(): array
    {
        $operations = [];
        foreach ($this->spec->document['paths'] as $path => $item) {
            foreach ($item as $method => $operation) {
                if (in_array($method, ['get', 'post', 'put', 'patch', 'delete'], true)) {
                    $operations["{$method} {$path}"] = $operation;
                }
            }
        }

        return $operations;
    }

    #[Test]
    public function the_document_is_structurally_sound_openapi_3(): void
    {
        $document = $this->spec->document;

        $this->assertMatchesRegularExpression('/^3\.\d+\.\d+$/', $document['openapi']);
        $this->assertNotEmpty($document['info']['title']);
        $this->assertNotEmpty($document['info']['version']);
        $this->assertNotEmpty($document['paths']);

        $ids = [];
        foreach ($this->documentedOperations() as $key => $operation) {
            $this->assertNotEmpty($operation['operationId'] ?? null, "{$key} needs an operationId");
            $this->assertNotContains($operation['operationId'], $ids, "{$key} reuses an operationId");
            $ids[] = $operation['operationId'];
            $this->assertNotEmpty($operation['summary'] ?? null, "{$key} needs a summary");
            $this->assertNotEmpty($operation['tags'] ?? null, "{$key} needs a tag");
            $this->assertNotEmpty($operation['responses'] ?? null, "{$key} needs responses");
        }
    }

    #[Test]
    public function every_reference_resolves(): void
    {
        $unresolved = [];
        $document = $this->spec->document;
        array_walk_recursive($document, function ($value, $key) use (&$unresolved): void {
            if ($key === '$ref') {
                try {
                    $this->spec->resolve($value);
                } catch (\RuntimeException) {
                    $unresolved[] = $value;
                }
            }
        });

        $this->assertSame([], $unresolved);
    }

    #[Test]
    public function every_real_api_route_is_documented_and_nothing_else_is(): void
    {
        $real = array_keys($this->apiRoutes());
        $documented = array_keys($this->documentedOperations());
        // Sanctum's unversioned CSRF route is documented too; it is checked below.
        $documented = array_values(array_diff($documented, ['get /sanctum/csrf-cookie']));

        // Laravel's route placeholders ({employee}) are the same names used in the document.
        sort($real);
        sort($documented);
        $this->assertSame($real, $documented, 'The OpenAPI paths must equal the registered /api/v1 routes.');

        $this->assertSame('sanctum/csrf-cookie', Route::getRoutes()->match(Request::create('/sanctum/csrf-cookie'))->uri(), 'The documented CSRF route exists.');
    }

    #[Test]
    public function documented_security_matches_the_route_middleware(): void
    {
        foreach ($this->apiRoutes() as $key => $route) {
            [$method, $path] = explode(' ', $key, 2);
            $operation = $this->spec->document['paths'][$path][$method];
            $protected = in_array('auth:sanctum', $route->gatherMiddleware(), true);

            if ($protected) {
                $this->assertNotEmpty($operation['security'] ?? [], "{$key} is protected by auth:sanctum and must declare security.");
                $schemes = array_merge(...array_map('array_keys', $operation['security']));
                $this->assertContains('bearerAuth', $schemes, $key);
                $this->assertContains('sessionCookie', $schemes, $key);
                $this->assertArrayHasKey('401', $operation['responses'], "{$key} must document 401.");
            } else {
                $this->assertSame([], $operation['security'] ?? null, "{$key} is public and must declare security: [].");
            }

            if (in_array($method, ['post', 'put', 'delete'], true) && $protected) {
                $needsXsrf = array_filter($operation['security'], fn (array $requirement) => array_key_exists('xsrfToken', $requirement)) !== [];
                $this->assertTrue($needsXsrf, "{$key} changes state, so the web scheme must include the XSRF header.");
                $this->assertArrayHasKey('419', $operation['responses'], "{$key} must document 419.");
            }
        }

        $schemes = $this->spec->document['components']['securitySchemes'];
        $this->assertSame(['type' => 'http', 'scheme' => 'bearer'], array_intersect_key($schemes['bearerAuth'], ['type' => 1, 'scheme' => 1]));
        $this->assertSame('cookie', $schemes['sessionCookie']['in']);
        $this->assertSame('X-XSRF-TOKEN', $schemes['xsrfToken']['name']);
    }

    #[Test]
    public function documented_error_statuses_are_only_ones_the_api_can_produce(): void
    {
        $allowed = ['200', '201', '204', '401', '404', '409', '419', '422', '429', '500'];

        foreach ($this->documentedOperations() as $key => $operation) {
            foreach (array_keys($operation['responses']) as $status) {
                $this->assertContains((string) $status, $allowed, "{$key} documents unexpected status {$status}");
            }
        }
    }

    #[Test]
    public function the_document_contains_no_secrets(): void
    {
        $raw = (string) file_get_contents(base_path('resources/openapi/openapi.yaml'));

        $this->assertDoesNotMatchRegularExpression('/\b\d+\|[A-Za-z0-9]{30,}/', $raw, 'No real-looking Sanctum token.');
        $this->assertDoesNotMatchRegularExpression('/BEGIN (RSA |EC )?PRIVATE KEY/', $raw);
        $this->assertDoesNotMatchRegularExpression('/(APP_KEY|DB_PASSWORD|SEED_ADMIN_PASSWORD)\s*[:=]/i', $raw);
        $this->assertDoesNotMatchRegularExpression('/base64:[A-Za-z0-9+\/=]{20,}/', $raw);

        $dbPassword = (string) getenv('DB_PASSWORD');
        if ($dbPassword !== '') {
            $this->assertStringNotContainsString($dbPassword, $raw);
        }
        // Passwords appear only as the obvious placeholder.
        preg_match_all('/password:\s*(\S+)/', $raw, $matches);
        foreach ($matches[1] as $value) {
            $this->assertContains(trim($value, "'\" ,}"), ['your-password-here', '{', 'string'], "Unexpected password example {$value}");
        }
    }

    #[Test]
    public function the_session_cookie_scheme_uses_the_real_cookie_name(): void
    {
        $scheme = $this->spec->document['components']['securitySchemes']['sessionCookie'];

        // The name Laravel derives from APP_NAME (config/session.php) with the project's default configuration.
        preg_match('/^APP_NAME="?([^"\n]+)"?$/m', (string) file_get_contents(base_path('.env.example')), $match);
        $expected = Str::slug($match[1]).'-session';

        $this->assertSame('zylu-ems-session', $expected, 'the default configuration names the cookie zylu-ems-session');
        $this->assertSame($expected, $scheme['name']);
        $this->assertStringContainsString($expected, $scheme['description']);
        $this->assertStringNotContainsString('name: session', (string) file_get_contents(base_path('resources/openapi/openapi.yaml')));
    }

    #[Test]
    public function the_documentation_does_not_promise_bearer_try_it_out_everywhere(): void
    {
        $raw = (string) file_get_contents(base_path('resources/openapi/openapi.yaml'));

        foreach (['SANCTUM_STATEFUL_DOMAINS', 'stateful origin', 'external client'] as $needle) {
            $this->assertStringContainsString($needle, $raw, "the spec must explain the stateful-origin limitation ({$needle})");
        }
        $this->assertStringContainsString('401', $this->spec->document['components']['securitySchemes']['bearerAuth']['description']);
        $this->assertStringContainsString('stateful', $this->spec->document['paths']['/auth/login']['post']['description']);

        $guide = (string) file_get_contents(dirname(base_path()).'/docs/API_DOCUMENTATION.md');
        $readme = (string) file_get_contents(dirname(base_path()).'/README.md');
        foreach ([$guide, $readme] as $document) {
            $this->assertStringContainsString('stateful', $document);
            $this->assertDoesNotMatchRegularExpression('/works? (with|for) both (authentication )?(methods|schemes) in every/i', $document);
        }
    }
}
