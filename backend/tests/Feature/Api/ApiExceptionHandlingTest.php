<?php

namespace Tests\Feature\Api;

use App\Infrastructure\Persistence\Models\User;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Http\Request;
use Illuminate\Session\TokenMismatchException;
use Illuminate\Support\Facades\Route;
use PHPUnit\Framework\Attributes\Test;
use RuntimeException;
use Tests\TestCase;

/**
 * End-to-end checks of JSON-forced API error handling through the real HTTP kernel,
 * middleware and exception handler. Routes under /api/v1/__test exist only inside this test.
 * No database access is required.
 */
class ApiExceptionHandlingTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        Route::middleware('api')->prefix('api/v1/__test')->group(function (): void {
            Route::get('accept', fn (Request $request) => ['expects_json' => $request->expectsJson()]);
            Route::post('validate', function (Request $request) {
                $request->validate(['name' => ['required', 'string']]);

                return ['ok' => true];
            });
            Route::get('protected', fn () => ['ok' => true])->middleware('auth:sanctum');
            Route::get('forbidden', fn () => throw new AuthorizationException('policy internals'));
            Route::get('missing-model', fn () => throw (new ModelNotFoundException)->setModel(User::class, [7]));
            Route::get('get-only', fn () => ['ok' => true]);
            Route::get('csrf', fn () => throw new TokenMismatchException);
            Route::get('throttled', fn () => ['ok' => true])->middleware('throttle:1,1');
            Route::get('crash', fn () => throw new RuntimeException('connection string with secrets'));
        });
    }

    #[Test]
    public function unknown_api_routes_return_the_json_not_found_envelope_even_for_html_clients(): void
    {
        $this->get('/api/v1/does-not-exist', ['Accept' => 'text/html'])
            ->assertNotFound()
            ->assertHeader('Content-Type', 'application/json')
            ->assertExactJson(['message' => 'The requested resource was not found.', 'code' => 'NOT_FOUND']);
    }

    #[Test]
    public function api_requests_are_forced_to_expect_json(): void
    {
        $this->get('/api/v1/__test/accept', ['Accept' => 'text/html'])
            ->assertOk()
            ->assertExactJson(['expects_json' => true]);
    }

    #[Test]
    public function validation_errors_use_the_422_envelope_with_field_errors(): void
    {
        $this->post('/api/v1/__test/validate', [], ['Accept' => 'text/html'])
            ->assertUnprocessable()
            ->assertJsonPath('code', 'VALIDATION_FAILED')
            ->assertJsonStructure(['message', 'code', 'errors' => ['name']]);
    }

    #[Test]
    public function unauthenticated_requests_get_401_json_instead_of_a_login_redirect(): void
    {
        $this->get('/api/v1/__test/protected')
            ->assertUnauthorized()
            ->assertExactJson(['message' => 'Unauthenticated.', 'code' => 'UNAUTHENTICATED']);
    }

    #[Test]
    public function authorization_failures_return_403_without_leaking_the_reason(): void
    {
        $this->getJson('/api/v1/__test/forbidden')
            ->assertForbidden()
            ->assertExactJson(['message' => 'This action is unauthorized.', 'code' => 'FORBIDDEN']);
    }

    #[Test]
    public function missing_models_return_404_without_leaking_the_model_class(): void
    {
        $response = $this->getJson('/api/v1/__test/missing-model')
            ->assertNotFound()
            ->assertJsonPath('code', 'NOT_FOUND');

        $this->assertStringNotContainsString('User', (string) $response->getContent());
        $this->assertStringNotContainsString('App\\\\Models', (string) $response->getContent());
    }

    #[Test]
    public function wrong_http_methods_return_405(): void
    {
        $this->postJson('/api/v1/__test/get-only')
            ->assertMethodNotAllowed()
            ->assertJsonPath('code', 'METHOD_NOT_ALLOWED');
    }

    #[Test]
    public function csrf_token_mismatches_return_419(): void
    {
        $this->getJson('/api/v1/__test/csrf')
            ->assertStatus(419)
            ->assertJsonPath('code', 'CSRF_TOKEN_MISMATCH');
    }

    #[Test]
    public function rate_limited_requests_return_429_with_retry_after(): void
    {
        $this->getJson('/api/v1/__test/throttled')->assertOk();

        $this->getJson('/api/v1/__test/throttled')
            ->assertTooManyRequests()
            ->assertJsonPath('code', 'TOO_MANY_REQUESTS')
            ->assertHeader('Retry-After');
    }

    #[Test]
    public function unexpected_errors_return_a_generic_500_when_debug_is_off(): void
    {
        config(['app.debug' => false]);

        $response = $this->getJson('/api/v1/__test/crash')
            ->assertInternalServerError()
            ->assertExactJson(['message' => 'Server error.', 'code' => 'SERVER_ERROR']);

        $this->assertStringNotContainsString('secrets', (string) $response->getContent());
        $this->assertStringNotContainsString('trace', (string) $response->getContent());
    }

    #[Test]
    public function non_api_requests_keep_laravels_default_rendering(): void
    {
        $response = $this->get('/not-an-api-route', ['Accept' => 'text/html'])->assertNotFound();

        $this->assertStringNotContainsString('"code"', (string) $response->getContent());
    }
}
