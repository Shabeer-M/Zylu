<?php

namespace Tests\Unit\Http;

use App\Application\Auth\Exceptions\InvalidCredentials;
use App\Application\Auth\Exceptions\TooManyLoginAttempts;
use App\Application\Auth\Exceptions\Unauthenticated;
use App\Http\Exceptions\ApiExceptionRenderer;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;
use RuntimeException;
use Symfony\Component\HttpKernel\Exception\HttpException;
use Symfony\Component\HttpKernel\Exception\TooManyRequestsHttpException;

/**
 * Framework-free unit tests of the renderer's mapping rules.
 * End-to-end behaviour through the HTTP kernel is covered in Feature\Api\ApiExceptionHandlingTest.
 */
class ApiExceptionRendererTest extends TestCase
{
    #[Test]
    public function it_ignores_non_api_requests(): void
    {
        $renderer = new ApiExceptionRenderer(debug: false);

        $this->assertNull($renderer->render(new RuntimeException('boom'), Request::create('/dashboard')));
    }

    #[Test]
    public function it_lets_exceptions_that_carry_their_own_response_pass_through(): void
    {
        $renderer = new ApiExceptionRenderer(debug: false);
        $exception = new HttpResponseException(new JsonResponse(['custom' => true], 202));

        $this->assertNull($renderer->render($exception, Request::create('/api/v1/anything')));
    }

    /**
     * @return array<string, array{0: int, 1: string, 2: string}>
     */
    public static function knownHttpStatuses(): array
    {
        return [
            'forbidden' => [403, 'FORBIDDEN', 'This action is unauthorized.'],
            'not found' => [404, 'NOT_FOUND', 'The requested resource was not found.'],
            'method not allowed' => [405, 'METHOD_NOT_ALLOWED', 'The HTTP method is not allowed for this resource.'],
            'csrf token mismatch' => [419, 'CSRF_TOKEN_MISMATCH', 'CSRF token mismatch.'],
            'too many requests' => [429, 'TOO_MANY_REQUESTS', 'Too many requests. Please try again later.'],
        ];
    }

    #[Test]
    #[DataProvider('knownHttpStatuses')]
    public function it_maps_known_http_statuses_to_stable_codes_without_echoing_exception_messages(
        int $status,
        string $code,
        string $message,
    ): void {
        $renderer = new ApiExceptionRenderer(debug: false);

        $response = $renderer->render(new HttpException($status, 'internal detail'), Request::create('/api/v1/x'));

        $this->assertNotNull($response);
        $this->assertSame($status, $response->getStatusCode());
        $this->assertSame(['message' => $message, 'code' => $code], $response->getData(true));
    }

    /**
     * @return array<string, array{0: int, 1: string}>
     */
    public static function otherHttpStatuses(): array
    {
        return [
            'bad request' => [400, 'BAD_REQUEST'],
            'uri too long' => [414, 'URI_TOO_LONG'],
            'service unavailable' => [503, 'SERVICE_UNAVAILABLE'],
        ];
    }

    #[Test]
    #[DataProvider('otherHttpStatuses')]
    public function it_derives_codes_for_other_statuses_from_the_reason_phrase(int $status, string $code): void
    {
        $renderer = new ApiExceptionRenderer(debug: false);

        $response = $renderer->render(new HttpException($status), Request::create('/api/v1/x'));

        $this->assertNotNull($response);
        $this->assertSame($status, $response->getStatusCode());
        $this->assertSame($code, $response->getData(true)['code']);
    }

    #[Test]
    public function it_preserves_rate_limit_headers(): void
    {
        $renderer = new ApiExceptionRenderer(debug: false);

        $response = $renderer->render(new TooManyRequestsHttpException(42), Request::create('/api/v1/x'));

        $this->assertNotNull($response);
        $this->assertSame('42', $response->headers->get('Retry-After'));
    }

    #[Test]
    public function invalid_credentials_become_a_generic_401(): void
    {
        $response = (new ApiExceptionRenderer(debug: true))->render(new InvalidCredentials, Request::create('/api/v1/auth/login'));

        $this->assertNotNull($response);
        $this->assertSame(401, $response->getStatusCode());
        $this->assertSame(['message' => 'The provided credentials are incorrect.', 'code' => 'INVALID_CREDENTIALS'], $response->getData(true));
    }

    #[Test]
    public function too_many_login_attempts_become_429_with_retry_after(): void
    {
        $response = (new ApiExceptionRenderer(debug: false))->render(new TooManyLoginAttempts(37), Request::create('/api/v1/auth/login'));

        $this->assertNotNull($response);
        $this->assertSame(429, $response->getStatusCode());
        $this->assertSame('37', $response->headers->get('Retry-After'));
        $this->assertSame(['message' => 'Too many requests. Please try again later.', 'code' => 'TOO_MANY_REQUESTS'], $response->getData(true));
    }

    #[Test]
    public function an_application_unauthenticated_exception_becomes_401_unauthenticated(): void
    {
        $response = (new ApiExceptionRenderer(debug: false))->render(new Unauthenticated, Request::create('/api/v1/auth/me'));

        $this->assertNotNull($response);
        $this->assertSame(401, $response->getStatusCode());
        $this->assertSame(['message' => 'Unauthenticated.', 'code' => 'UNAUTHENTICATED'], $response->getData(true));
    }

    #[Test]
    public function unexpected_errors_are_generic_when_debug_is_off(): void
    {
        $renderer = new ApiExceptionRenderer(debug: false);

        $response = $renderer->render(new RuntimeException('DB password is hunter2'), Request::create('/api/v1/x'));

        $this->assertNotNull($response);
        $this->assertSame(500, $response->getStatusCode());
        $this->assertSame(['message' => 'Server error.', 'code' => 'SERVER_ERROR'], $response->getData(true));
        $this->assertStringNotContainsString('hunter2', (string) $response->getContent());
    }

    #[Test]
    public function unexpected_errors_include_diagnostics_but_no_trace_when_debug_is_on(): void
    {
        $renderer = new ApiExceptionRenderer(debug: true);

        $response = $renderer->render(new RuntimeException('detail'), Request::create('/api/v1/x'));

        $this->assertNotNull($response);
        $body = $response->getData(true);
        $this->assertSame('SERVER_ERROR', $body['code']);
        $this->assertSame(RuntimeException::class, $body['debug']['exception']);
        $this->assertSame('detail', $body['debug']['message']);
        $this->assertArrayNotHasKey('trace', $body['debug']);
    }
}
