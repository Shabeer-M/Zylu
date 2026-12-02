# Security Design

| | |
|---|---|
| Status | Draft. Web/mobile auth approach confirmed in Phase 1 review (C6, 2026-12-01). Implemented through M11 and the UI redesign on the local branch chain; no formal final approval is recorded in this repository, so the status stays Draft pending human review (2026-12-02). |
| Related | [ADR-003 Authentication](adr/ADR-003-authentication.md) · [API_SPECIFICATION.md §4](API_SPECIFICATION.md#4-authentication) · [PLATFORM_CONFIGURATION.md](PLATFORM_CONFIGURATION.md) |

## 1. Threat model (scope-appropriate)

| Asset | Threat | Primary control |
|---|---|---|
| Employee PII (names, emails, phones) | Unauthenticated access | `auth:sanctum` on every employee and department route |
| Credentials | Brute force, credential stuffing | Failed-login limit (5 failed attempts/min per normalised email + IP; the 6th is refused without checking credentials), bcrypt hashing, generic error messages with equal hash work for unknown emails |
| Access tokens (mobile) | Theft from device storage or logs | Keychain/Keystore via `flutter_secure_storage`. Never logged. Per-token `expires_at` (7 days). Revoked on logout. |
| Token issuance | Non-official clients requesting tokens | **Not preventable by design** (§2.4). Bounded by credential secrecy, rate limiting, expiry and revocation. |
| Session (web) | Token theft via XSS | HttpOnly session cookie. **No token in JS-readable storage.** |
| Session (web) | CSRF | Sanctum XSRF cookie + `X-XSRF-TOKEN` header. `SameSite=Lax`. CORS allow-list. |
| Database | SQL injection | Query builder bindings only. Sort whitelist. LIKE wildcards escaped. |
| Data integrity | Mass assignment, invalid data | Form Requests → typed DTOs. Models use `$fillable` only inside Infrastructure mappers. DB constraints. |
| Secrets | Leakage via VCS | `.env` git-ignored. Only `.env.example` with placeholders. No secrets in `--dart-define` files. |
| Errors | Information disclosure | `APP_DEBUG=false` outside local. Generic 500 message. Structured error codes. |

## 2. Authentication approach per platform

| Client | Mechanism | Credential storage | Why |
|---|---|---|---|
| Android | Sanctum **personal access token** (Bearer) | Android Keystore-backed encrypted storage (`flutter_secure_storage`). Never `shared_preferences`. | Native apps have no browser cookie jar or CSRF exposure. Tokens are the Sanctum-recommended approach for mobile. |
| iOS | Sanctum **personal access token** (Bearer) | iOS Keychain (`flutter_secure_storage`, `first_unlock_this_device` accessibility) | Same as Android |
| Web | Sanctum **SPA cookie authentication** (stateful session) | HttpOnly, Secure (prod), SameSite=Lax session cookie, managed by the browser | Any token readable by Dart on the web is readable by injected JavaScript (XSS). `localStorage` and `sessionStorage` are not secure token stores. With SPA auth, nothing secret is exposed to JS. |

The API routes are **identical** for all clients. `auth:sanctum` accepts either a valid bearer token or a valid stateful session.

### 2.1 Mobile token lifecycle

```mermaid
sequenceDiagram
    participant App as Flutter (mobile)
    participant API as Laravel
    App->>API: POST /api/v1/auth/login {email, password, device_name}
    API->>API: failed-login limiter (reserve) → verify bcrypt hash → clear limiter
    API->>API: revoke existing tokens with same (user, device_name)
    API-->>App: 200 {user, token{access_token, expires_at}}
    App->>App: store token in Keychain/Keystore
    App->>API: GET /api/v1/employees  (Authorization: Bearer …)
    API-->>App: 200
    App->>API: POST /api/v1/auth/logout (Bearer)
    API->>API: delete current token row
    API-->>App: 204 → App deletes stored token
```

Behaviour below was verified against the Sanctum v4.5.0 source (`Guard::isValidAccessToken`, `HasApiTokens::createToken`, `PruneExpired`).

| Aspect | Decision |
|---|---|
| **TTL configuration** | `AUTH_TOKEN_TTL_MINUTES` (default `10080` = 7 days), read via a small `config/auth_tokens.php` (`ttl_minutes`). |
| **Sanctum global expiration** | `config/sanctum.php` `'expiration' => null`, the shipped default, left unchanged. The per-token `expires_at` is the **single** expiry mechanism, so there are no two competing settings. |
| **`expires_at` generation** | In `SanctumAuthenticator::issueToken()`: `$expiresAt = Carbon::now()->addMinutes(config('auth_tokens.ttl_minutes'))`, then `$user->createToken($deviceName, ['*'], $expiresAt)`. Sanctum persists it in `personal_access_tokens.expires_at`. The login response returns that stored value as ISO-8601 UTC (`2026-12-08T09:30:00Z` for a login at `2026-12-01T09:30:00Z`). This is a technical instant in Infrastructure, not a business date (ADR-002 §9). |
| **Expired-token rejection** | Sanctum's guard rejects any token where `expires_at` is in the past. The request is unauthenticated → `401 UNAUTHENTICATED`. The Flutter client clears its stored token and routes to login. There is no refresh token, so the user re-authenticates (acceptable for an admin tool). |
| **One token per device** | On successful token-mode login, `$user->tokens()->where('name', $deviceName)->delete()` runs before issuing, so tokens don't accumulate per device. |
| **Logout (token)** | `currentAccessToken()` is a `PersonalAccessToken` → `->delete()` removes **only that row**. Other devices stay signed in. Later use of the token → `401`. |
| **Pruning** | `sanctum:prune-expired --hours=24` is scheduled daily. It deletes tokens whose `expires_at` is more than 24 h in the past. Expired-but-unpruned tokens are already rejected by the guard. Pruning is housekeeping, not security. |
| **Abilities** | `['*']` (single Administrator role, A2/C1). |
| **`last_used_at`** | Updated by Sanctum on each use (default behaviour). Informational only. |

**How token expiry is tested** (TESTING_STRATEGY §5.5):
- Log in at a frozen instant (`$this->freezeTime()`). Assert `expires_at` = login + TTL in the response **and** in the database.
- `$this->travel(TTL − 1)->minutes()` → `GET /auth/me` returns 200.
- `$this->travel(TTL + 1)->minutes()` from login → 401 `UNAUTHENTICATED`.
- A token row with a manually past `expires_at` → 401.
- `sanctum:prune-expired --hours=24` deletes only tokens expired more than 24 h ago.
- Between requests in one test, auth guards are reset (`$this->app['auth']->forgetGuards()`) so the cached user from an earlier request cannot mask expiry or logout.

### 2.2 Web SPA session lifecycle

```mermaid
sequenceDiagram
    participant B as Browser (Flutter Web @ app origin)
    participant API as Laravel (API origin, same site)
    B->>API: GET /sanctum/csrf-cookie (withCredentials)
    API-->>B: 204 Set-Cookie: XSRF-TOKEN (JS-readable), laravel_session (HttpOnly)
    B->>API: POST /api/v1/auth/login {email,password}  X-XSRF-TOKEN, Origin=app origin
    API->>API: statefulApi → session + CSRF check → failed-login limiter → verify hash → guard('web')->login() (regenerates the session ID, destroys the old session, rotates the CSRF token)
    API-->>B: 200 {user}  Set-Cookie: laravel_session (rotated)
    B->>API: GET /api/v1/employees (cookies + X-XSRF-TOKEN)
    API-->>B: 200
    B->>API: POST /api/v1/auth/logout
    API->>API: guard('web')->logout, session invalidate, regenerateToken
    API-->>B: 204
```

Requirements and constraints:
- **Approved (C6):** the Web app and API are deployed under **compatible domains**, sharing a registrable domain (e.g. `app.example.com` and `api.example.com`, or `localhost` with different ports in development). Assumption A9 is confirmed.
- Dio on web uses the browser adapter (`BrowserHttpClientAdapter` from `package:dio/browser.dart`, backed by `dio_web_adapter`) with `withCredentials = true`. An `XsrfInterceptor` (web only) copies the `XSRF-TOKEN` cookie value into the `X-XSRF-TOKEN` header for state-changing requests.
- Session lifetime: `SESSION_LIFETIME=120` minutes idle. `expire_on_close=false`.
- **Session logout:** the request is authenticated with a `TransientToken` (Sanctum's marker for cookie sessions). The logout use case calls the `Authenticator` port, which runs `Auth::guard('web')->logout()`, then `$request->session()->invalidate()` (destroys the server-side session record and rotates the session ID), then `$request->session()->regenerateToken()` (new CSRF token). The old session cookie is then useless, so later requests get `401`.

### 2.3 Web configuration checklist (cookies, CORS, CSRF, stateful domains)

All values must be consistent. A mismatch in any one breaks web login.

| Area | Setting | Development | Production | Why |
|---|---|---|---|---|
| Origins | Web app origin | `http://localhost:8080` (fixed `--web-port`) | `https://app.example.com` | Must be stable for the allow-lists below |
| Origins | API origin | `http://localhost:8000` | `https://api.example.com` | Same registrable domain as the app |
| Origins | Host naming | Use `localhost` for **both** origins. Never mix with `127.0.0.1` (that is a different site, so cookies won't be sent). | — | Same-site cookie delivery |
| Stateful | `SANCTUM_STATEFUL_DOMAINS` | `localhost:8080` | `app.example.com` | Marks requests from the app origin as stateful (session mode) |
| Stateful | `bootstrap/app.php` | `$middleware->statefulApi()` | same | Enables Sanctum's frontend middleware for `/api` |
| Cookie | `SESSION_DRIVER` | `database` | `database` (or `redis`) | Server-side session store |
| Cookie | `SESSION_DOMAIN` | *(empty → host-only cookie for `localhost`)* | `.example.com` | Prod: lets `app.` read the `XSRF-TOKEN` set by `api.`. Dev: some browsers reject `Domain=localhost`. |
| Cookie | `SESSION_SECURE_COOKIE` | `false` (HTTP on loopback) | `true` | HTTPS-only cookies in production |
| Cookie | `SESSION_SAME_SITE` | `lax` | `lax` | Same-site requests carry cookies; cross-site requests do not |
| Cookie | `SESSION_HTTP_ONLY` | `true` | `true` | Session ID never readable by JS |
| Cookie | `XSRF-TOKEN` cookie | JS-readable by design (contains no credential) | same | Double-submit CSRF protection |
| CSRF | Pre-login call | `GET /sanctum/csrf-cookie` | same | Issues the `XSRF-TOKEN` cookie |
| CSRF | Header | `X-XSRF-TOKEN` on POST, PUT and DELETE | same | Laravel's `ValidateCsrfToken` checks it for stateful requests |
| CORS | `allowed_origins` (`CORS_ALLOWED_ORIGINS`) | `http://localhost:8080` | `https://app.example.com` | Exact origins only, never `*` (`*` is invalid with credentials) |
| CORS | `supports_credentials` | `true` | `true` | Browser sends and accepts cookies cross-origin |
| CORS | `paths` | `api/*`, `sanctum/csrf-cookie` | same | |
| CORS | `allowed_headers` | includes `X-XSRF-TOKEN`, `Content-Type`, `Accept`, `X-Requested-With` | same | |
| Client | Dio adapter | `withCredentials = true` | same | Otherwise the browser drops cookies |
| Transport | Scheme | HTTP (loopback only) | **HTTPS only** + HSTS | Secure cookies require HTTPS |

### 2.4 Web client guarantees and security boundaries (C6)

**How the API distinguishes the flows.**
- Sanctum's stateful configuration (`statefulApi()` + `SANCTUM_STATEFUL_DOMAINS`) marks a request as stateful when its `Origin`/`Referer` matches a configured first-party domain. Only then is a session started.
- The login endpoint uses **session mode** when the request has a session. A session-mode login never returns a token, even if `device_name` is sent.
- Every other request is **token mode**, and requires `device_name`.

**Guarantees made by the official Flutter Web client.** These are enforced in client code and tested:
- It **never sends `device_name`**. A misconfigured (non-stateful) web deployment therefore makes web login fail loudly with `422`, instead of silently switching the official web client to bearer tokens.
- It **rejects any login response containing a `token`**. The web `AuthRepository` discards the token without storing it and returns `ConfigurationFailure` ("Web authentication is misconfigured"). `BrowserSessionStore` has no token-writing method.
- It **never stores authentication tokens** in `localStorage`, `sessionStorage`, IndexedDB or `shared_preferences`. An architecture test forbids these in auth code, and the Chrome integration test inspects browser storage after login.
- It uses cookie-based Sanctum authentication only (`withCredentials`, XSRF header).

**Guarantees made by the official mobile clients:** bearer tokens via token mode, stored only through `flutter_secure_storage` (Keychain / Keystore).

**What the design does *not* guarantee** (accurate security boundary):
- The API **cannot** tell an "official" client from any other HTTP client. Any client holding **valid administrator credentials** can obtain a personal access token by sending a non-stateful login with `device_name`. That includes a script, a third-party tool, or a page on a non-allow-listed origin.
- **CORS is not an access control.** It only stops browsers from exposing responses to pages on non-allow-listed origins. Non-browser clients ignore it.
- **The absence of `device_name` is a client convention**, not a server-side barrier.
- **XSS on the official web origin** could still act as the logged-in user through the cookie session for as long as the page is open ("session riding"). The cookie approach removes *token exfiltration*, not XSS itself. XSS is mitigated separately by Flutter's rendering model, a Content-Security-Policy and no `HtmlElementView` with untrusted content.

**Actual controls on credentials and tokens:**
- Credential secrecy and bcrypt hashing.
- **Failed-login limiting** (M4 decisions C and C1):
  - at most 5 failed attempts per normalised email + IP per minute;
  - the next attempt is refused with `429` **before** credentials are checked;
  - successes don't count and clear the counter.
- Generic failure responses.
- **No mixed credentials** (M4 decision B): a stateful (web-origin) request carrying a bearer token is refused with `401`. This stops the API from silently switching between session and token authentication for the web origin. It isn't an access control (see above).

**Known limits of the failed-login limiter** (accepted for this scope):
- **Password spraying:** one IP trying many *different* emails is limited only per email.
- **Proxies:** behind a reverse proxy, the client IP needs trusted proxies configured. Otherwise every client shares the proxy's IP, so one client's failures could lock out others for that email.
- Token expiry (`expires_at`, 7 days) and server-side revocation on logout.
- HTTPS in production.
- Token scope equal to the authenticating user. With one Administrator role, a token grants nothing the credentials did not already grant.
- **Documented, not implemented:** an "in-memory bearer token on web" mode (re-login after every refresh) exists only as an option for a future deployment that cannot share a domain. Enabling it would require a new ADR, explicit human approval, an explicit build-time flag (`WEB_AUTH_MODE=memory_token`, default `cookie`) and its own tests. It is **not built** in this assessment.

Tests that enforce this policy are listed in [TESTING_STRATEGY.md §5.5 and §6](TESTING_STRATEGY.md#55-api-feature-tests-testsfeatureapiv1).

## 3. Backend implementation outline

- **`bootstrap/app.php`:** `$m->statefulApi()`, plus `RejectBearerTokensOnStatefulRequests` appended to the `api` group (decision B).
- **`AppServiceProvider::boot()`:** the `api` rate limiter (`RateLimiter::for('api')`).
- **Failed-login limit:** enforced by the `Login` use case through the `LoginAttemptLimiter` port, implemented by `CacheLoginAttemptLimiter` on Laravel's cache-backed `RateLimiter`.
- `routes/api.php`:
  ```text
  /api/v1
    POST auth/login            (failed-login limit in the Login use case)
    middleware auth:sanctum, throttle:api
      POST auth/logout
      GET  auth/me
      apiResource employees    (whereNumber id)
      apiResource departments  (whereNumber id)
  ```
- `Login` use case → `Authenticator` port:
  - `verify(Credentials): ?AuthenticatedUser`
  - `issueToken(AuthenticatedUser, deviceName): IssuedToken`
  - `startSession(AuthenticatedUser): void`
  - `revokeCurrent(): void`
  
  `SanctumAuthenticator` implements this port:
  - `Hash::check` to verify credentials.
  - Same-device token deletion, then `createToken($deviceName, ['*'], $expiresAt)` (see §2.1).
  - `Auth::guard('web')->login()` for session mode. In Laravel 13 it regenerates the session ID, destroys the pre-login session and rotates the CSRF token itself; tests assert all three.
  - `revokeCurrent()`, which branches on `currentAccessToken()`: a `PersonalAccessToken` is deleted, while a `TransientToken` triggers web-guard logout, session invalidation and CSRF regeneration.
  
  For login, the controller decides the mode with `$request->hasSession()` and passes it to the use case.
- Failed logins: generic `INVALID_CREDENTIALS` regardless of which part was wrong. The same code path is used for unknown emails (a dummy hash check reduces timing differences). Failures are logged with an email hash and IP.

## 4. Password handling

- Hashing: Laravel's default **bcrypt**, `BCRYPT_ROUNDS=12` (`4` only in the testing env for speed). The `hashed` cast is on `User::password`.
- Seeded admin passwords come from env. The seeder refuses weak or default values in `production`.
- Minimum password policy for any future user creation: `Password::min(12)->letters()->numbers()`. No user-management endpoint is in scope.

## 5. Authorization strategy

- **Approved (A2 / C1)**: there is a single Administrator role, so authentication equals authorization. Every authenticated user is an administrator with full access, enforced by the `auth:sanctum` route group. There are no additional roles, no permissions matrix and no RBAC. No `role` column, Policy classes or token abilities are built.
- **Provisioning**: administrator accounts are created only by `AdminUserSeeder` (credentials from env) or by an authorised operator with server access (e.g. running the seeder or `php artisan tinker` on the server). **Public registration is disabled**: no registration route or controller exists, and a test asserts `POST /api/v1/auth/register` returns 404.
- **Future extension (not in scope)**: if roles are ever approved, add a `role` column, Laravel Policies and token abilities. The `403 FORBIDDEN` envelope is already part of the error contract.

## 6. Input validation

- Every input goes through a **Form Request** (Presentation) and becomes a **typed DTO** before it reaches a use case. Use cases never see raw arrays or `Request`.
- Domain constructors re-check invariants (valid date, enum) as defence in depth.
- Query parameters: integer ranges for `page`/`per_page`. `sort` is validated against an explicit whitelist and mapped to column names in the repository, never interpolated. `search` is length-limited and wildcard-escaped.

## 7. CORS

`config/cors.php`:

| Setting | Value |
|---|---|
| `paths` | `['api/*', 'sanctum/csrf-cookie']` |
| `allowed_origins` | from `CORS_ALLOWED_ORIGINS` (comma-separated, e.g. `http://localhost:8080` in dev, `https://app.example.com` in prod). **Never `*`.** |
| `allowed_methods` | `['GET','POST','PUT','DELETE','OPTIONS']` |
| `allowed_headers` | `['Accept','Authorization','Content-Type','X-Requested-With','X-XSRF-TOKEN']` |
| `supports_credentials` | `true` (required for SPA cookies) |
| `max_age` | `600` |

Native mobile apps are not subject to CORS.

## 8. Authentication error handling

| Situation | API | Flutter behaviour |
|---|---|---|
| Wrong credentials | `401 INVALID_CREDENTIALS` | Inline form error "Email or password is incorrect". The `UnauthorizedInterceptor` **ignores** `/auth/login`. |
| Missing, expired or revoked token or session | `401 UNAUTHENTICATED` | Clear the session store, notify `AuthBloc` → redirect to login with "Your session has expired" |
| Too many failed attempts (5 per minute per email + IP) | `429 TOO_MANY_REQUESTS` + `Retry-After` | "Too many attempts. Try again in N seconds." |
| CSRF mismatch (web) | `419 CSRF_TOKEN_MISMATCH` | Refetch `/sanctum/csrf-cookie` once and retry, otherwise show an error |

## 9. Transport and platform hardening

- Production API is **HTTPS only** (HSTS at the web server). Release Flutter builds refuse non-HTTPS `API_BASE_URL`.
- Android: cleartext traffic is allowed **only in the debug source set** (`network_security_config` for `10.0.2.2` and `localhost`). Release manifests do not allow cleartext.
- iOS: `NSAllowsLocalNetworking=YES` only (local development hosts). No global `NSAllowsArbitraryLoads`.
- Web hosting (production): serve with a Content-Security-Policy restricting `connect-src` to the API origin. Documented in the README deployment notes.
- Logging: Dio `LogInterceptor` is enabled only in debug builds, with `Authorization` and cookie headers redacted.
