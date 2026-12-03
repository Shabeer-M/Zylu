<?php

namespace Tests\Feature\Api\Documentation;

use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/** Swagger UI at /api/documentation and the raw document at /api/openapi.json. */
class ApiDocumentationTest extends TestCase
{
    #[Test]
    public function swagger_ui_is_served_as_html_that_points_at_the_local_specification(): void
    {
        $response = $this->get('/api/documentation')->assertOk();

        $this->assertStringStartsWith('text/html', (string) $response->headers->get('Content-Type'));
        $html = (string) $response->getContent();
        $this->assertStringContainsString("url: '/api/openapi.json'", $html);
        $this->assertStringContainsString('/api/documentation/assets/swagger-ui-bundle.js', $html);
        $this->assertStringNotContainsString('unpkg.com', $html, 'No CDN: Swagger UI is served from the composer package.');
        $this->assertStringNotContainsString('cdn', strtolower($html));
    }

    #[Test]
    public function the_documentation_routes_need_no_session_cookie_or_credentials(): void
    {
        $this->get('/api/documentation')->assertOk()->assertCookieMissing('laravel-session');
        $this->get('/api/openapi.json')->assertOk();
    }

    #[Test]
    public function the_raw_specification_is_an_openapi_3_json_document(): void
    {
        $response = $this->get('/api/openapi.json')->assertOk();

        $this->assertStringStartsWith('application/json', (string) $response->headers->get('Content-Type'));
        $document = $response->json();
        $this->assertMatchesRegularExpression('/^3\.\d+\.\d+$/', $document['openapi']);
        $this->assertSame('Zylu Employee Management API', $document['info']['title']);
        $this->assertArrayHasKey('/employees', $document['paths']);
        $this->assertArrayHasKey('bearerAuth', $document['components']['securitySchemes']);
    }

    #[Test]
    public function only_the_whitelisted_swagger_ui_files_are_served(): void
    {
        $this->get('/api/documentation/assets/swagger-ui.css')->assertOk();
        $this->get('/api/documentation/assets/swagger-ui-bundle.js')->assertOk();
        $this->get('/api/documentation/assets/swagger-initializer.js')->assertNotFound();
        $this->get('/api/documentation/assets/..%2F..%2F..%2F.env')->assertNotFound();
        $this->get('/api/documentation/assets/composer.json')->assertNotFound();
    }

    #[Test]
    public function the_documentation_can_be_switched_off(): void
    {
        config(['api_docs.enabled' => false]);

        $this->get('/api/documentation')->assertNotFound();
        $this->get('/api/openapi.json')->assertNotFound();
        $this->get('/api/documentation/assets/swagger-ui.css')->assertNotFound();
    }
}
