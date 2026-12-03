  # API Specification — v1

  | | |
  |---|---|
  | Status | Draft. Updated for Phase 1 review clarifications C1–C8 and technical review TR1–TR6 (2026-12-01). Implemented through M11 and the UI redesign on the local branch chain; no formal final approval is recorded in this repository, so the status stays Draft pending human review (2026-12-02). |
  | Base URL | `{API_ORIGIN}/api/v1` (e.g. `http://localhost:8000/api/v1` in development) |
  | Format | JSON, UTF-8. Requests send `Accept: application/json`. JSON is forced for all `/api/*` responses. |
  | Auth | Laravel Sanctum. Bearer token (mobile) or session cookie + XSRF (web). See [SECURITY_DESIGN.md](SECURITY_DESIGN.md). |
  | Dates | `joining_date` uses `YYYY-MM-DD` (date-only). Timestamps use ISO-8601 UTC (`2026-12-01T09:30:00Z`). "Today" is the **business date** in `Asia/Kolkata` (C5), from the injected Clock. |

  ## 1. Conventions

  - Resource ids are positive integers. Non-numeric ids do not match the route and return 404.
  - `PUT` is a full replacement: every writable field is required.
  - Field names are `snake_case`.
  - Unknown query parameters are ignored. Known parameters with invalid values return 422.
  - Responses never include stack traces when `APP_DEBUG=false`.

  ## 2. Success envelopes

  **Single resource**
  ```json
  { "data": { … }, "meta": { "as_of": "2026-12-01" } }
  ```
  `meta` appears only where it adds information. `as_of` appears on employee responses. It is the request's business date (`Asia/Kolkata`): read **once per request** through the request-scoped `BusinessDate` and used for every derived value, the `highlighted` filter and `joining_date` validation in that request, even if the request crosses midnight ([ADR-002 §3](adr/ADR-002-employee-highlighting-rule.md#3-request-scoped-business-date)).

  **Collection (paginated)**
  ```json
  {
    "data": [ … ],
    "meta": {
      "pagination": { "current_page": 2, "per_page": 15, "total": 63, "last_page": 5, "from": 16, "to": 30 },
      "as_of": "2026-12-01"
    },
    "links": {
      "first": "…/employees?page=1&per_page=15",
      "last":  "…/employees?page=5&per_page=15",
      "prev":  "…/employees?page=1&per_page=15",
      "next":  "…/employees?page=3&per_page=15"
    }
  }
  ```
  `links` preserve the active query parameters. `from` and `to` are `null` when the page is empty. A page beyond `last_page` returns `200` with `data: []`.

  **No content**: `204` with an empty body (logout, delete).

  ## 3. Error envelope

  ```json
  {
    "message": "The given data was invalid.",
    "code": "VALIDATION_FAILED",
    "errors": {
      "email": ["The email has already been taken."],
      "joining_date": ["The joining date must not be in the future."]
    }
  }
  ```
  `errors` is present only for `422`. `code` is a stable machine-readable string. Flutter branches on `code`, never on `message`.

  | HTTP | `code` | When |
  |---|---|---|
  | 401 | `UNAUTHENTICATED` | Missing, invalid, expired or revoked token or session |
  | 401 | `INVALID_CREDENTIALS` | Login failed (wrong email or password). The message is generic. |
  | 403 | `FORBIDDEN` | Authenticated but not permitted. Reserved; see A2. |
  | 404 | `EMPLOYEE_NOT_FOUND` / `DEPARTMENT_NOT_FOUND` / `NOT_FOUND` | Unknown resource or route |
  | 405 | `METHOD_NOT_ALLOWED` | Wrong HTTP verb |
  | 409 | `DEPARTMENT_HAS_EMPLOYEES` | Deleting a department in use |
  | 409 | `DUPLICATE_EMPLOYEE` | A race on a unique email or code that slipped past validation (DB constraint backstop) |
  | 419 | `CSRF_TOKEN_MISMATCH` | Web session request without a valid XSRF token |
  | 422 | `VALIDATION_FAILED` | Invalid body or query |
  | 429 | `TOO_MANY_REQUESTS` | Rate limit exceeded. Includes the `Retry-After` header. |
  | 500 | `SERVER_ERROR` | Unexpected error. The message is generic. |

  ## 4. Authentication

  ### 4.0 Web only: CSRF cookie

  `GET /sanctum/csrf-cookie` is Sanctum's built-in, unversioned route. It returns `204` and sets the `XSRF-TOKEN` cookie. The Web client calls it before login.

  ### 4.1 `POST /auth/login`

  **Failed-login limit (M4 decisions C and C1).**
  - **What counts:** at most **5 failed attempts** per **normalised email** (trimmed, lower-cased) **+ client IP** in a **60-second fixed window** that starts at the first counted attempt.
  - **What doesn't count:** a successful login never counts, and it **clears** the counter for that email and IP. Validation failures (`422`) never count either.
  - **When the limit is reached:** the next attempt returns `429 TOO_MANY_REQUESTS` with `Retry-After` (seconds left in the window, 1–60). **Credentials are not checked**, so a correct password gets the same `429` and nothing is revealed about validity. Blocked attempts don't extend the window.
  - **Separate counters:** each email and IP pair is limited independently.
  - **Where it's enforced:** in the `Login` use case. The attempt is reserved atomically *before* credentials are checked, so parallel requests can't slip extra guesses through. There is no route throttle middleware.

  | Field | Rules |
  |---|---|
  | `email` | required, string, email, max 255 |
  | `password` | required, string, max 255 |
  | `device_name` | required **in token mode** (mobile), string, max 100. Ignored in session mode. |

  **Mode selection.** The API decides which flow to use from Sanctum's stateful-request configuration and the shape of the request:

  | Condition | Mode | Result |
  |---|---|---|
  | Request is **stateful**: its `Origin`/`Referer` matches `SANCTUM_STATEFUL_DOMAINS`, so `statefulApi()` starts a session (`$request->hasSession()`) | **Session** | Credentials verified, session regenerated, response contains **no token**. `device_name` is ignored even if sent. |
  | Request is **not stateful** | **Token** | `device_name` is required (missing → `422`). On success a personal access token is returned. |

  **No mixing (M4 decision B).** A stateful request (one that has a session because it came from the web origin) that also carries `Authorization: Bearer` is refused with `401 UNAUTHENTICATED`, on every `/api` route including login. Sanctum would otherwise silently prefer the session, or fall back to the token. Requests without a stateful origin, such as the mobile apps, are unaffected. This isn't an access control: a client can drop its `Origin`/`Referer` and use token mode.

  **Client obligations (official clients).**
  - The **mobile** app (Android/iOS) uses token mode. It always sends `device_name` and stores the token only in platform-secure storage (Keychain / Keystore via `flutter_secure_storage`).
  - The **official Flutter Web** client uses session (cookie) mode only:
    - It never sends `device_name`.
    - It rejects (discards, never stores) any login response containing a `token`, and reports a configuration error.
    - It never stores authentication tokens in `localStorage` or `sessionStorage`.

    So if the web deployment is misconfigured as non-stateful, the official web client's login fails with `422` instead of silently switching to tokens.

  **Security boundary (stated accurately).** Mode selection describes the **intended** flow for each official client. It is **not** an access control that stops other clients from obtaining tokens:
  - Any HTTP client with **valid administrator credentials** can request token mode by omitting a stateful `Origin` and sending `device_name`. That includes a script, a non-official app, or a browser page on an origin that is not allow-listed.
  - CORS only stops a *browser* from letting a non-allow-listed page **read** the response. Non-browser clients ignore CORS. Neither CORS nor the absence of `device_name` makes token issuance impossible.
  - The real controls on token issuance are the credentials themselves, the failed-login limit (5 failed attempts per minute per normalised email + IP), generic failure messages, token expiry and revocation, and HTTPS. Every token is bound to the user who authenticated, so obtaining one grants nothing beyond that user's own access.

  See [SECURITY_DESIGN.md §2.4](SECURITY_DESIGN.md#24-web-client-guarantees-and-security-boundaries-c6).

  - No registration endpoint exists. `POST /auth/register` returns `404` (C1).

  Token mode → `200` (example: login at `2026-12-01T09:30:00Z` with the default 7-day TTL)
  ```json
  {
    "data": {
      "user": { "id": 1, "name": "HR Admin", "email": "admin@example.com" },
      "token": { "type": "Bearer", "access_token": "7|Xb3…", "expires_at": "2026-12-08T09:30:00Z" }
    }
  }
  ```
  Session mode → `200`
  ```json
  { "data": { "user": { "id": 1, "name": "HR Admin", "email": "admin@example.com" } } }
  ```
  The session ID is regenerated on login.

  **Token lifecycle (token mode).** Full details are in [SECURITY_DESIGN.md §2.1](SECURITY_DESIGN.md#21-mobile-token-lifecycle).
  - **TTL configuration:** `AUTH_TOKEN_TTL_MINUTES` (default `10080` = 7 days) → `config('auth_tokens.ttl_minutes')`. Sanctum's global `sanctum.expiration` keeps its shipped default `null`, so the per-token `expires_at` is the single expiry mechanism.
  - **`expires_at` generation:** at issuance, `expires_at = issued_at + ttl_minutes`, passed to `createToken($deviceName, ['*'], $expiresAt)` and persisted in `personal_access_tokens.expires_at`. The response's `token.expires_at` is that stored value, serialised as ISO-8601 UTC.
  - **Expired tokens are rejected:** Sanctum's guard treats a token whose `expires_at` is in the past as invalid. The request is unauthenticated → `401 UNAUTHENTICATED`.
  - **One token per device:** on a successful token-mode login, the user's existing tokens with the same `device_name` are deleted before the new one is issued.
  - **Pruning:** `sanctum:prune-expired --hours=24` runs daily and deletes tokens that expired more than 24 hours ago.

  Errors: `401 INVALID_CREDENTIALS`, `422 VALIDATION_FAILED`, `429 TOO_MANY_REQUESTS`.

  ### 4.2 `POST /auth/logout` 🔒

  The API detects the mode from the authenticated credential. `$request->user()->currentAccessToken()` is a `PersonalAccessToken` for bearer requests and a `TransientToken` for cookie-session requests.
  - **Token mode:** deletes **only the current** token row (`currentAccessToken()->delete()`). Other devices' tokens are unaffected. Any later request with that token → `401`.
  - **Session mode:** `Auth::guard('web')->logout()`, then `$request->session()->invalidate()` (destroys the session record and issues a new session ID), then `$request->session()->regenerateToken()` (new CSRF token). Any later request with the old session cookie → `401`.

  Returns `204`. Errors: `401`.

  ### 4.3 `GET /auth/me` 🔒

  `200`
  ```json
  { "data": { "id": 1, "name": "HR Admin", "email": "admin@example.com" } }
  ```
  Errors: `401`.

  ## 5. Employees 🔒

  ### 5.1 Employee resource

  ```json
  {
    "id": 42,
    "employee_code": "ZYL-0042",
    "first_name": "Ananya",
    "last_name": "Rao",
    "full_name": "Ananya Rao",
    "email": "ananya.rao@example.com",
    "phone": "+91 98450 12345",
    "designation": "Senior Engineer",
    "department": { "id": 3, "name": "Engineering" },
    "joining_date": "2021-11-30",
    "status": "active",
    "years_of_service": 5,
    "is_highlighted": true,
    "created_at": "2026-11-02T10:15:00Z",
    "updated_at": "2026-11-20T08:01:44Z"
  }
  ```

  | Field | Notes |
  |---|---|
  | `status` | `"active"` or `"inactive"` |
  | `years_of_service` | Completed whole calendar years as of `meta.as_of` (BR-4). 29 February joiners complete a year on 28 February in non-leap years. **Derived, not stored.** |
  | `is_highlighted` | `true` iff active AND more than five calendar years (BR-1). **Derived, not stored. Clients must not recalculate it.** It can be `true` while `years_of_service` is `5` (5 years and N days). |
  | `phone` | Nullable |

  ### 5.2 `GET /employees`

  | Param | Type / rules | Default | Semantics |
  |---|---|---|---|
  | `page` | integer ≥ 1 | 1 | |
  | `per_page` | integer 1–100 | 15 | |
  | `search` | string, max 100 | — | *Contains* match on first name, last name, combined name ("first last"), email and employee code. See §5.2.1. |
  | `status` | `active` \| `inactive` | — | |
  | `department_id` | integer, must exist | — | |
  | `highlighted` | `true` \| `false` \| `1` \| `0` | — | `true`: highlighted only. `false`: non-highlighted only. Uses the policy cutoff (ADR-002). |
  | `sort` | one of `name`, `-name`, `joining_date`, `-joining_date`, `employee_code`, `-employee_code`, `created_at`, `-created_at` | `name` | `name` sorts by last name, then first name. `id` is always appended as a tiebreaker for stable pagination. |

  All filters combine with **AND**.

  #### 5.2.1 Search semantics

  `full_name` is **derived**, not a column. Search matches it by evaluating the concatenation in SQL:

  ```sql
  WHERE ( first_name    LIKE :p ESCAPE '!'
       OR last_name     LIKE :p ESCAPE '!'
       OR CONCAT(first_name, ' ', last_name) LIKE :p ESCAPE '!'
       OR email         LIKE :p ESCAPE '!'
       OR employee_code LIKE :p ESCAPE '!' )
  ```

  - **Normalisation:** trim, then collapse internal whitespace runs to one space. "  Ananya   Rao " becomes "Ananya Rao". An empty result after trimming means no search filter.
  - **Escaping:** the input is escaped with `!` as the explicit escape character (`!` → `!!`, `%` → `!%`, `_` → `!_`), then wrapped as `%term%` and bound as a parameter. Literal `%`, `_` and `!` in the input therefore match only themselves. An explicit `ESCAPE` clause is used instead of relying on MySQL's default backslash escape, which interacts with `NO_BACKSLASH_ESCAPES` and PHP string escaping.
  - **Collation:** columns use `utf8mb4_0900_ai_ci`, so matching is **case-insensitive and accent-insensitive** ("rao" matches "Rao", "jose" matches "José"). This is intentional and documented.
  - **Combined name:** matches "first last" order (e.g. "Ananya Rao", "nya R"). Reverse order ("Rao Ananya") is not matched. Searching a single word already matches either name.
  - **Performance:** leading-wildcard `LIKE` and `CONCAT` cannot use indexes. This is acceptable for NFR-04 (10k rows). The upgrade path is a FULLTEXT index (DATABASE_DESIGN §3).

  `200` collection envelope with `meta.as_of`. Errors: `401`, `422` (e.g. `sort=salary`, `per_page=500`, `department_id=999999`).

  Example: `GET /api/v1/employees?search=rao&status=active&highlighted=true&sort=-joining_date&page=1&per_page=20`

  ### 5.3 `GET /employees/{id}`

  `200` single envelope with `meta.as_of`. Errors: `401`, `404 EMPLOYEE_NOT_FOUND`.

  ### 5.4 `POST /employees`

  | Field | Rules |
  |---|---|
  | `employee_code` | required, string, regex `^[A-Z0-9-]{3,20}$`, unique. Entered by the administrator, never generated by the server (C4). |
  | `first_name` | required, string, 1–100 characters, trimmed |
  | `last_name` | required, string, 1–100 characters, trimmed |
  | `email` | required, `email:rfc`, max 255, unique (case-insensitive), stored lowercase |
  | `phone` | nullable, string, max 20, regex `^\+?[0-9 ()-]{7,20}$` |
  | `designation` | required, string, 1–100 characters |
  | `department_id` | required, integer, exists in `departments` |
  | `joining_date` | required, `date_format:Y-m-d` (a real calendar date: `2023-02-29` is rejected), ≥ `1950-01-01`, ≤ **business today** (BR-10). Enforced by the custom `JoiningDateNotInFuture` rule, not Laravel's `before_or_equal:today`, which would use UTC. The rule reads the request-scoped `BusinessDate`, the same date used for `is_highlighted` and `meta.as_of` (ADR-002 §3). |
  | `status` | required, `active` \| `inactive` |

  `201` single envelope with a `Location: /api/v1/employees/{id}` header. Errors: `401`, `422`, `409 DUPLICATE_EMPLOYEE` (race backstop only).

  ### 5.5 `PUT /employees/{id}`

  Same fields and rules as POST. The uniqueness checks ignore the employee being updated. Returns `200` single envelope. Errors: `401`, `404`, `422`, `409`.

  ### 5.6 `DELETE /employees/{id}`

  **Hard delete** (D4): the row is permanently removed. Returns `204`. Errors: `401`, `404`.

  ## 6. Departments 🔒

  ### 6.1 Department resource

  ```json
  {
    "id": 3,
    "name": "Engineering",
    "description": "Product engineering and platform teams.",
    "employees_count": 18,
    "created_at": "2026-11-01T00:00:00Z",
    "updated_at": "2026-11-01T00:00:00Z"
  }
  ```

  ### 6.2 `GET /departments`

  | Param | Rules | Default |
  |---|---|---|
  | `page` | integer ≥ 1 | 1 |
  | `per_page` | integer 1–100 | 50 |
  | `search` | string, max 100 (contains, on name) | — |
  | `sort` | `name`, `-name`, `created_at`, `-created_at` | `name` |

  `200` collection envelope. `employees_count` comes from a `withCount` aggregate, not stored.

  **Complete department lists for clients.** Flutter's form dropdown and list filter need **every** department, and the first page is not assumed to contain them all. The client uses the standard paginated contract and **fetches all pages**:
  - `GET /departments?per_page=100&sort=name&page=1`, then `page=2`, and so on until `meta.pagination.current_page >= last_page`. Results are merged and de-duplicated by `id`.
  - A safety cap of **20 pages (2,000 departments)** applies. Exceeding it is reported as an explicit failure, never silently truncated.
  - No additional endpoint is introduced. See ARCHITECTURE §4.3 and TESTING_STRATEGY §6.4.

  ### 6.3 `GET /departments/{id}`

  Returns `200`. Errors: `404 DEPARTMENT_NOT_FOUND`.

  ### 6.4 `POST /departments`

  | Field | Rules |
  |---|---|
  | `name` | required, string, 2–100 characters, trimmed, unique (case-insensitive) |
  | `description` | nullable, string, max 1000 |

  Returns `201` with a `Location` header. Errors: `401`, `422`.

  ### 6.5 `PUT /departments/{id}`

  Same rules, unique ignoring itself. Returns `200`. Errors: `401`, `404`, `422`.

  ### 6.6 `DELETE /departments/{id}`

  Returns `204` when the department has no employees. Otherwise returns `409 DEPARTMENT_HAS_EMPLOYEES`, and the department is unchanged. Errors: `401`, `404`.

  ## 7. Status code summary

  | Endpoint | 200 | 201 | 204 | 401 | 404 | 409 | 419 | 422 | 429 |
  |---|---|---|---|---|---|---|---|---|---|
  | POST /auth/login | ✓ | | | ✓ | | | ✓ (web) | ✓ | ✓ |
  | POST /auth/logout | | | ✓ | ✓ | | | ✓ (web) | | |
  | GET /auth/me | ✓ | | | ✓ | | | | | |
  | GET /employees | ✓ | | | ✓ | | | | ✓ | ✓ |
  | GET /employees/{id} | ✓ | | | ✓ | ✓ | | | | ✓ |
  | POST /employees | | ✓ | | ✓ | | ✓ | ✓ (web) | ✓ | ✓ |
  | PUT /employees/{id} | ✓ | | | ✓ | ✓ | ✓ | ✓ (web) | ✓ | ✓ |
  | DELETE /employees/{id} | | | ✓ | ✓ | ✓ | | ✓ (web) | | ✓ |
  | Departments (same pattern) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ (delete) | ✓ (web) | ✓ | ✓ |

  `403 FORBIDDEN` is part of the envelope contract but not emitted while A2 (single administrator role) holds.

  ## 8. Rate limits

  | Limiter | Limit | Key |
  |---|---|---|
  | Failed-login limit (`Login` use case, not a route limiter) | 5 **failed** attempts / minute (fixed window); a success doesn't count and clears it | normalised (trimmed, lower-cased) email + IP |
  | `api` | 120 / minute | user id (authenticated) or IP |

  ## 9. Versioning

  All routes live under `/api/v1`. Breaking changes require `/api/v2`. Additive fields are non-breaking, so clients must ignore unknown fields.

  ## 10. Dashboard 🔒

  ### 10.1 `GET /dashboard/summary`

  The admin dashboard's figures in one request, all for one business date (`meta.as_of`, Asia/Kolkata).

  ```json
  {
    "data": {
      "employees": { "total": 68, "active": 54, "inactive": 14, "long_service": 34 },
      "departments": { "total": 8 },
      "recent_employees": [ { "...": "the employee resource of §5.1, newest joining date first, at most 5" } ]
    },
    "meta": { "as_of": "2026-12-01" }
  }
  ```

  * `long_service` counts **active employees with strictly more than five calendar years of service**, with the same cutoff as `GET /employees?highlighted=true` (ADR-002), so the two always agree. Clients display it and never recompute it.
  * The number of database queries is fixed (five counts and one short page) and does not grow with the amount of data.
  * Errors: `401`, `429`, `500`.

  ## 11. Documentation endpoints (public)

  | Endpoint | Purpose |
  |---|---|
  | `GET /api/documentation` | Swagger UI |
  | `GET /api/openapi.json` | The OpenAPI 3 document ([API_DOCUMENTATION.md](API_DOCUMENTATION.md)) |

  Both return `404` when `API_DOCS_ENABLED=false`. They are outside `/api/v1` and carry no session or rate limit.
