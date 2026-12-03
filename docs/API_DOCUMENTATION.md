# API documentation (OpenAPI / Swagger)

The API is documented with an **OpenAPI 3.0.3** specification and served as a Swagger UI.

| What | Where |
|---|---|
| Swagger UI (interactive) | `GET /api/documentation` (for example `http://localhost:8000/api/documentation`) |
| Raw specification (JSON) | `GET /api/openapi.json` |
| Specification source (YAML) | [`backend/resources/openapi/openapi.yaml`](../backend/resources/openapi/openapi.yaml) |
| Human-readable contract | [API_SPECIFICATION.md](API_SPECIFICATION.md) |
| Switch off | `API_DOCS_ENABLED=false` (both routes then return 404) |

![Swagger UI](screenshots/swagger-ui.png)

## How it is built

The specification is **hand-written** and kept next to the code, then served by Laravel (`App\Http\Controllers\Docs\ApiDocumentationController`). Swagger UI's files come from the `swagger-api/swagger-ui` composer package and are served by the application itself, so there is **no CDN and no external request**. The YAML is converted to JSON on request with `symfony/yaml`.

Why hand-written and not generated: annotation generators (for example l5-swagger) would put OpenAPI attributes into the HTTP layer, and inference tools cannot see this project's custom response envelope, derived fields and error codes. A hand-written file stays accurate **because tests compare it to the running application** (below).

## What is documented

15 operations in 4 tags, every one of them present in the codebase (nothing is invented):

| Tag | Operations |
|---|---|
| Authentication | `POST /auth/login`, `POST /auth/logout`, `GET /auth/me`, `GET /sanctum/csrf-cookie` |
| Dashboard | `GET /dashboard/summary` |
| Employees | `GET /employees`, `POST /employees`, `GET/PUT/DELETE /employees/{employee}` |
| Departments | `GET /departments`, `POST /departments`, `GET/PUT/DELETE /departments/{department}` |

Each operation lists its purpose, authentication, parameters (path, query, header), request body with rules and examples, success and error responses (with the real `code` values), pagination, filtering and sorting.

### Authentication in the document

* `bearerAuth` (HTTP bearer): Sanctum personal access token from `POST /auth/login` in token mode. Valid until `token.expires_at` (default 7 days); `POST /auth/logout` revokes only the current token.
* `sessionCookie` + `xsrfToken`: web session mode. The session cookie is HttpOnly and is named `zylu-ems-session` with the default configuration (`<slug of APP_NAME>-session`; `SESSION_COOKIE` overrides it). The XSRF value comes from the readable `XSRF-TOKEN` cookie.
* `POST /auth/login` is the only public API operation (`security: []`). There is no registration endpoint.

## Trying requests ("Try it out"): what works where

**Swagger UI's *Try it out* does not support both authentication methods in every deployment.** Which one works depends on whether the page is served from a *stateful origin*, that is, an origin listed in `SANCTUM_STATEFUL_DOMAINS`. Sanctum decides this from the request's `Origin` header or, when there is none (a browser's same-origin GET), its `Referer`.

| Where Swagger UI is served | Bearer token (mobile style) | Web session + CSRF |
|---|---|---|
| **A non-stateful origin**, for example local development: API and Swagger on `localhost:8000`, the stateful web app on `localhost:8080` | **Works.** Log in with `device_name`, paste the token into *Authorize* | Not applicable: the requests are not stateful |
| **A stateful origin**, which is the recommended single-origin deployment (the web app and Swagger on the same host, `SANCTUM_STATEFUL_DOMAINS=<that host>`) | **Does not work.** Every request is stateful, so a bearer token is refused with `401 UNAUTHENTICATED`, and a token cannot even be obtained here (token-mode login from a stateful origin is session mode and needs the XSRF header: `419` without it) | Possible by hand (below); **not verified in a browser**, only with `curl` |
| An external client (curl, Postman, Insomnia, a script): no `Origin`/`Referer` | **Works** | Works only if you send an `Origin`/`Referer` of a stateful origin and manage cookies yourself |

### Why a stateful origin rejects bearer tokens

This is a security decision (M4, decision B), implemented by `RejectBearerTokensOnStatefulRequests`, and it is **not relaxed for the documentation page**. A browser app has a session; if a bearer token were accepted next to it, Sanctum would silently prefer one credential over the other. The request is refused instead. It is not an access control (a client can simply omit `Origin`/`Referer` and use token mode, see SECURITY_DESIGN §2.4); it keeps the official web client from mixing the two flows.

Observed against a local server with `SANCTUM_STATEFUL_DOMAINS=localhost:8000` (`GET /api/v1/auth/me` with a valid token):

| Request headers | Result |
|---|---|
| none besides `Authorization` (curl) | `200` |
| `Origin: http://localhost:8001` (not stateful) | `200` |
| `Origin: http://localhost:8000` (stateful) | `401 {"code":"UNAUTHENTICATED"}` |
| `Referer: http://localhost:8000/api/documentation` only (a same-origin Swagger GET) | `401 {"code":"UNAUTHENTICATED"}` |

### Testing bearer authentication safely

Use a client that sends no `Origin`/`Referer`. Nothing here weakens any protection:

```bash
# 1. token-mode login: needs device_name; the response contains the token
curl -s -X POST https://<host>/api/v1/auth/login \
  -H 'Accept: application/json' -H 'Content-Type: application/json' \
  -d '{"email":"<administrator-email>","password":"<password>","device_name":"my-laptop"}'

# 2. call the API with it (put the token in an environment variable rather than the command line)
curl -s https://<host>/api/v1/auth/me -H 'Accept: application/json' -H "Authorization: Bearer $TOKEN"

# 3. revoke it
curl -s -X POST https://<host>/api/v1/auth/logout -H "Authorization: Bearer $TOKEN" -H 'Accept: application/json'
```

Or use a non-stateful copy of the documentation: run the API locally (or a staging instance) where `SANCTUM_STATEFUL_DOMAINS` does not include the Swagger host, and use *Authorize* with the token. Never paste a production token into a shared screen or a ticket; tokens are credentials.

### How web session authentication and CSRF work

1. `GET /sanctum/csrf-cookie` (`204`) sets two cookies: the readable `XSRF-TOKEN` and the HttpOnly session cookie `zylu-ems-session`.
2. Every state-changing request, **including login**, must send the URL-decoded `XSRF-TOKEN` value in the `X-XSRF-TOKEN` header. Without it the answer is `419 CSRF_TOKEN_MISMATCH`.
3. `POST /auth/login` from a stateful origin is session mode: no `device_name`, **no token in the response**; the session cookie authenticates later requests, and the session ID is regenerated.
4. `POST /auth/logout` destroys the session and rotates the CSRF token: read the new `XSRF-TOKEN` cookie before the next login.

Verified with `curl` and a cookie jar against a stateful origin: `csrf-cookie` 204, login without the header 419, login with it 200, `me` with the cookie 200, logout without the header 419, logout with it 204.

In Swagger UI on a stateful origin this can be done by hand: call `GET /sanctum/csrf-cookie`, copy the `XSRF-TOKEN` cookie's value from the browser's developer tools (URL-decode it) into *Authorize → xsrfToken*, then call `POST /auth/login` without `device_name`. The browser attaches the session cookie by itself. **This was not exercised in a browser**; the official web client is the supported way to use the session flow.

### Error responses

All errors use `{ "message", "code", "errors"? }`. Documented statuses (only those the API can produce): `200`, `201`, `204`, `401`, `404`, `409`, `419`, `422`, `429` (with `Retry-After`), `500`. `400`, `403` and `405` are not documented as operation responses: validation failures are reported as `422`, `403` is reserved while there is a single administrator role, and `405` only occurs for unsupported verbs.

## How the documentation is kept honest

Tests in `backend/tests/Feature/Api/Documentation/` run with the normal suite (`composer test`):

| Test | Proves |
|---|---|
| `ApiDocumentationTest` | Swagger UI and the JSON are served; no CDN; only whitelisted asset files are served; the docs switch off |
| `OpenApiContractTest` | The document is valid OpenAPI 3 (operation ids, tags, all `$ref`s resolve); **every registered `/api/v1` route is documented and nothing else is**; documented security matches the route middleware (`auth:sanctum` → bearer + session, state-changing → XSRF + `419`); only producible status codes appear; **no secrets** (no token-like strings, keys, `APP_KEY`/`DB_PASSWORD`, only placeholder passwords) |
| `OpenApiResponsesTest` | **Real responses** from the application (login in both modes, 429 with `Retry-After`, list/show/create/update/delete for employees and departments, validation, 404/409, the dashboard) are validated against the documented schemas, including "a property is returned but not documented" |

Adding or changing a route without updating `openapi.yaml` fails the suite.

## Editing the specification

1. Edit `backend/resources/openapi/openapi.yaml`.
2. Quote any description containing a comma or colon inside a `{ ... }` flow mapping (a plain YAML rule that breaks the parser otherwise).
3. Run `composer test`. Open `/api/documentation` to check it.
