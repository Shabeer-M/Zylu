<?php

namespace Tests\Feature\Api\V1\Auth;

use Illuminate\Cookie\CookieValuePrefix;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Testing\TestResponse;
use PHPUnit\Framework\Attributes\Test;
use Symfony\Component\HttpFoundation\Cookie;
use Symfony\Component\HttpFoundation\Response;
use Tests\Support\Auth\EnforcedCsrfToken;

/**
 * API_SPECIFICATION §4.0–§4.3, session (cookie) mode for the Flutter Web client:
 * AC-12, AC-14, AC-16 and M4 decisions B and D.
 *
 * Requests go through a browser-like cookie jar: the raw (encrypted) cookies the API set are sent
 * back, and the raw XSRF-TOKEN cookie is copied into X-XSRF-TOKEN, exactly as a browser + Dio do.
 * Decision D: these tests use the DATABASE session driver, so destroying the server-side session
 * on logout is observable in the sessions table.
 */
class SessionAuthenticationTest extends AuthFeatureTestCase
{
    private const WEB_ORIGIN = 'http://localhost:8080';

    /** @var array<string, string> raw cookie values, as a browser stores them */
    private array $jar = [];

    protected function setUp(): void
    {
        parent::setUp();

        // Decision D. The `session.store` singleton (used by the web guard) may already hold the
        // array store from .env.testing; drop it and the guards so the guard and the HTTP pipeline
        // share one database-backed store, as in production.
        config(['session.driver' => 'database']);
        $this->app['session']->forgetDrivers();
        $this->app->forgetInstance('session.store');
        $this->app['auth']->forgetGuards();

        // Laravel skips CSRF validation while unit tests run; enforce it so 419 is really tested.
        config(['sanctum.middleware.validate_csrf_token' => EnforcedCsrfToken::class]);
        $this->createAdmin();
    }

    #[Test]
    public function the_csrf_cookie_endpoint_sets_a_readable_xsrf_cookie_and_an_http_only_session_cookie(): void
    {
        $response = $this->browser('GET', '/sanctum/csrf-cookie')->assertNoContent();

        $this->assertFalse($this->cookie($response, 'XSRF-TOKEN')->isHttpOnly(), 'The XSRF token is JS-readable by design.');
        $session = $this->cookie($response, $this->sessionCookieName());
        $this->assertTrue($session->isHttpOnly(), 'The session ID is never readable by JS.');
        $this->assertSame(Cookie::SAMESITE_LAX, $session->getSameSite());
    }

    #[Test]
    public function a_stateful_login_starts_a_regenerated_session_and_never_returns_a_token_even_with_a_device_name(): void
    {
        $admin = $this->admin();
        $this->browser('GET', '/sanctum/csrf-cookie');
        $before = $this->sessionId();
        $csrfBefore = $this->decrypt($this->jar['XSRF-TOKEN']);

        $response = $this->browser('POST', self::LOGIN, ['email' => 'admin@example.com', 'password' => self::PASSWORD, 'device_name' => 'sent-anyway'])->assertOk();

        $response->assertExactJson(['data' => ['user' => ['id' => $admin, 'name' => 'HR Admin', 'email' => 'admin@example.com']]]);
        $this->assertSame(0, DB::table('personal_access_tokens')->count(), 'No token row in session mode.');
        $this->assertNotSame($before, $this->sessionId(), 'The session ID is regenerated on login.');
        $this->assertFalse(DB::table('sessions')->where('id', $before)->exists(), 'The pre-login session is destroyed (no fixation).');
        $this->assertNotSame($csrfBefore, $this->decrypt($this->jar['XSRF-TOKEN']), 'The CSRF token is rotated on login.');
        $this->assertSame($admin, DB::table('sessions')->where('id', $this->sessionId())->value('user_id'));
    }

    #[Test]
    public function me_works_through_the_session_cookie(): void
    {
        $this->loginThroughBrowser();

        $this->freshRequest()->browser('GET', '/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.email', 'admin@example.com');
    }

    #[Test]
    public function a_stateful_login_without_the_xsrf_header_is_refused_with_419(): void
    {
        $this->browser('GET', '/sanctum/csrf-cookie');

        $this->browser('POST', self::LOGIN, ['email' => 'admin@example.com', 'password' => self::PASSWORD], xsrf: false)
            ->assertStatus(419)
            ->assertExactJson(['message' => 'CSRF token mismatch.', 'code' => 'CSRF_TOKEN_MISMATCH']);

        $this->freshRequest()->browser('GET', '/api/v1/auth/me')->assertUnauthorized();
    }

    #[Test]
    public function a_stateful_login_with_wrong_credentials_is_the_generic_401_and_leaves_the_session_anonymous(): void
    {
        $this->browser('GET', '/sanctum/csrf-cookie');

        $this->browser('POST', self::LOGIN, ['email' => 'admin@example.com', 'password' => 'Wrong-Password-1'])
            ->assertUnauthorized()
            ->assertJsonPath('code', 'INVALID_CREDENTIALS');

        $this->freshRequest()->browser('GET', '/api/v1/auth/me')->assertUnauthorized();
    }

    #[Test]
    public function logout_destroys_the_server_side_session_and_rotates_the_csrf_token(): void
    {
        $this->loginThroughBrowser();
        $oldSessionCookie = $this->jar[$this->sessionCookieName()];
        $oldSessionId = $this->sessionId();
        $oldCsrf = $this->decrypt($this->jar['XSRF-TOKEN']);

        $this->freshRequest()->browser('POST', '/api/v1/auth/logout')->assertNoContent();

        $this->assertFalse(DB::table('sessions')->where('id', $oldSessionId)->exists(), 'The old session record is destroyed.');
        $this->assertNotSame($oldCsrf, $this->decrypt($this->jar['XSRF-TOKEN']), 'A new CSRF token is issued.');

        // Replaying the old session cookie (an attacker who copied it) no longer authenticates.
        $this->jar[$this->sessionCookieName()] = $oldSessionCookie;
        $this->freshRequest()->browser('GET', '/api/v1/auth/me')->assertUnauthorized()->assertJsonPath('code', 'UNAUTHENTICATED');
    }

    #[Test]
    public function a_bearer_token_on_a_stateful_login_request_is_refused(): void
    {
        $this->browser('GET', '/sanctum/csrf-cookie');

        $this->browser('POST', self::LOGIN, ['email' => 'admin@example.com', 'password' => self::PASSWORD], bearer: '1|anything')
            ->assertUnauthorized()
            ->assertExactJson(['message' => 'Unauthenticated.', 'code' => 'UNAUTHENTICATED']);

        $this->assertSame(0, DB::table('personal_access_tokens')->count());
        $this->freshRequest()->browser('GET', '/api/v1/auth/me')->assertUnauthorized();
    }

    #[Test]
    public function a_valid_bearer_token_is_refused_on_a_stateful_request_instead_of_silently_falling_back(): void
    {
        $token = (string) $this->tokenLogin()->json('data.token.access_token');
        $this->flushHeaders();

        $this->freshRequest()->browser('GET', '/api/v1/auth/me', bearer: $token)
            ->assertUnauthorized()
            ->assertJsonPath('code', 'UNAUTHENTICATED');
    }

    #[Test]
    public function a_bearer_token_next_to_a_logged_in_session_is_refused(): void
    {
        $token = (string) $this->tokenLogin()->json('data.token.access_token');
        $this->flushHeaders();
        $this->loginThroughBrowser();

        $this->freshRequest()->browser('GET', '/api/v1/auth/me', bearer: $token)->assertUnauthorized();
        $this->freshRequest()->browser('POST', '/api/v1/auth/logout', bearer: $token)->assertUnauthorized();
        $this->assertSame(1, DB::table('personal_access_tokens')->count(), 'Neither credential was silently revoked.');
    }

    #[Test]
    public function mobile_bearer_requests_without_a_web_origin_are_unaffected(): void
    {
        $token = (string) $this->tokenLogin()->json('data.token.access_token');

        $this->freshRequest()->withToken($token)->getJson('/api/v1/auth/me')->assertOk();
    }

    private function loginThroughBrowser(): void
    {
        $this->browser('GET', '/sanctum/csrf-cookie')->assertNoContent();
        $this->browser('POST', self::LOGIN, ['email' => 'admin@example.com', 'password' => self::PASSWORD])->assertOk();
    }

    /**
     * One browser request from the web origin: sends the jar's raw cookies (and X-XSRF-TOKEN for
     * state-changing methods), then stores every cookie the response sets. Cookies whose value
     * is emptied or which expire are removed, as a browser would.
     *
     * @param  array<string, mixed>  $data
     * @return TestResponse<Response>
     */
    private function browser(string $method, string $uri, array $data = [], bool $xsrf = true, ?string $bearer = null): TestResponse
    {
        // Like a new PHP process per request in production: no session store, session data or
        // resolved user survives in memory from the previous request. Only the cookies carry state.
        $this->app['session']->forgetDrivers();
        $this->app->forgetInstance('session.store');
        $this->app['auth']->forgetGuards();
        $this->app->forgetInstance('auth.driver');

        $this->flushHeaders();
        $this->defaultCookies = [];
        $this->unencryptedCookies = $this->jar;
        $this->withCredentials(); // json() sends cookies only with credentials, like Dio's withCredentials

        $headers = ['Origin' => self::WEB_ORIGIN, 'Referer' => self::WEB_ORIGIN.'/', 'Accept' => 'application/json'];
        if ($xsrf && $method !== 'GET' && isset($this->jar['XSRF-TOKEN'])) {
            $headers['X-XSRF-TOKEN'] = $this->jar['XSRF-TOKEN'];
        }
        if ($bearer !== null) {
            $headers['Authorization'] = "Bearer {$bearer}";
        }

        $response = $this->withHeaders($headers)->json($method, $uri, $data);

        foreach ($response->headers->getCookies() as $cookie) {
            if ($cookie->isCleared() || (string) $cookie->getValue() === '') {
                unset($this->jar[$cookie->getName()]);

                continue;
            }
            $this->jar[$cookie->getName()] = (string) $cookie->getValue();
        }
        $this->unencryptedCookies = [];
        $this->withCredentials = false;

        return $response;
    }

    /**
     * @param  TestResponse<Response>  $response
     */
    private function cookie(TestResponse $response, string $name): Cookie
    {
        foreach ($response->headers->getCookies() as $cookie) {
            if ($cookie->getName() === $name) {
                return $cookie;
            }
        }

        $this->fail("Cookie {$name} was not set.");
    }

    private function sessionCookieName(): string
    {
        return (string) config('session.cookie');
    }

    private function sessionId(): string
    {
        return $this->decrypt($this->jar[$this->sessionCookieName()]);
    }

    private function decrypt(string $raw): string
    {
        return CookieValuePrefix::remove(Crypt::decryptString($raw));
    }

    private function admin(): int
    {
        return (int) DB::table('users')->where('email', 'admin@example.com')->value('id');
    }
}
