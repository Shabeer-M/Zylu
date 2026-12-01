# ADR-003: Authentication with Laravel Sanctum (tokens for mobile, SPA cookies for web)

| | |
|---|---|
| Status | Proposed. Approach confirmed in Phase 1 review (C1, C6, 2026-12-01). Awaiting final spec approval. |
| Date | 2026-12-01 |
| Decision drivers | D9, D10, NFR-03, brief §7 ("do not assume localStorage is secure"), C6 |

## Context

Sanctum supports two mechanisms:

1. **API tokens**: personal access tokens sent as `Authorization: Bearer`.
2. **SPA authentication**: Laravel's session cookie for first-party browser apps, protected by an XSRF token, with no token visible to JavaScript.

The Flutter app runs natively on Android and iOS and as a browser app on the Web. On native platforms, OS-backed secure storage (Keychain, Keystore) exists. In a browser, any token Dart can read can also be read by injected script. `localStorage`, `sessionStorage` and even IndexedDB are all exposed to XSS.

## Decision

- **Android and iOS** use **Sanctum personal access tokens**, stored with `flutter_secure_storage` (Keychain / Keystore). Each token carries an explicit `expires_at` (7 days). Tokens are replaced per device name on re-login, revoked on logout and pruned daily.
- **Web** uses **Sanctum SPA cookie authentication**:
  - `GET /sanctum/csrf-cookie` first, then `POST /api/v1/auth/login`.
  - The session lives in an HttpOnly, `SameSite=Lax`, `Secure` (prod) cookie.
  - Dio uses `withCredentials`, and the XSRF header is copied from the `XSRF-TOKEN` cookie.
  - **No token is stored by the web client.**
- **One set of API routes** for both. `auth:sanctum` accepts either credential. `/auth/login` chooses its mode by whether the request is stateful (a session exists because it came from a configured first-party origin).
- **Flutter abstracts the difference** behind `SessionStore` (`SecureSessionStore` vs `BrowserSessionStore`) and platform-specific Dio adapters and interceptors, selected once in DI with `kIsWeb`. Domain, use cases and BLoCs are identical on all platforms.
- **Backend abstracts Sanctum** behind the Application port `Authenticator`, implemented by `SanctumAuthenticator` in Infrastructure.
- **Authorization**: a single Administrator role (A2/C1). All authenticated users are administrators. There is no RBAC and no public registration. Accounts come from seeding or an authorised operator.
- **Deployment (C6)**: the Web app and API are deployed under compatible domains (same registrable domain). The full cookie, CORS, CSRF and stateful-domain configuration is in [SECURITY_DESIGN.md §2.3](../SECURITY_DESIGN.md#23-web-configuration-checklist-cookies-cors-csrf-stateful-domains).
- **No silent fallback in the official web client (C6)**:
  - The official Flutter Web client never sends `device_name`, rejects any login response containing a token, and never stores tokens in browser storage. A misconfigured deployment therefore fails loudly instead of degrading.
  - These are **client guarantees**. The API cannot stop *other* clients with valid credentials from requesting token mode, and CORS is not an access control. The real controls are credentials, rate limiting, expiry and revocation ([SECURITY_DESIGN.md §2.4](../SECURITY_DESIGN.md#24-web-client-guarantees-and-security-boundaries-c6)).
- **Token lifecycle**: per-token `expires_at` = issue time + `AUTH_TOKEN_TTL_MINUTES` (default 7 days). Sanctum's global `expiration` stays `null`. Expired tokens are rejected by the Sanctum guard (401). Logout deletes only the current token. Session logout invalidates the session and regenerates the CSRF token. Expired tokens are pruned daily ([SECURITY_DESIGN.md §2.1](../SECURITY_DESIGN.md#21-mobile-token-lifecycle)).

## Consequences

**Positive**
- The official Web client never holds a bearer token, so XSS cannot exfiltrate one. (XSS could still use the live cookie session while the page is open; see SECURITY_DESIGN §2.4.)
- Mobile follows the Sanctum-recommended approach.
- The API surface stays single and versioned.
- Logout is real revocation on both mechanisms.

**Negative / constraints**
- SPA auth requires the Web app and API to share a **registrable domain** (confirmed, A9/C6) and requires correct `SANCTUM_STATEFUL_DOMAINS`, `SESSION_DOMAIN` and CORS-with-credentials configuration (checklist in SECURITY_DESIGN §2.3).
- Two code paths in login and logout (token vs session) must both be tested (covered in TESTING_STRATEGY §5.5).
- Local Web development must use a fixed port (`8080`).

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Bearer token on Web stored in `localStorage` / `shared_preferences` | XSS can exfiltrate a 7-day credential. Explicitly disallowed by the brief. |
| Bearer token on Web held **in memory only** | Secure against persistence theft but forces re-login on every refresh. Documented only, and **not built**. Enabling it would need a new ADR, approval, an explicit `WEB_AUTH_MODE` flag and its own tests (SECURITY_DESIGN §2.4). |
| Session cookies for mobile too | Native apps would need cookie jars and CSRF handling. Tokens are simpler and recommended for mobile. |
| Laravel Passport / OAuth2 | Heavier than needed for a first-party app. The brief mandates Sanctum. |
| Short-lived access token + refresh token | Not offered by Sanctum natively. Adds complexity beyond assessment needs. 7-day expiry with re-login is acceptable for an admin tool. |
