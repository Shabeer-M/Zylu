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

* `bearerAuth` (HTTP bearer): Sanctum personal access token from `POST /auth/login` in token mode (mobile). Valid until `token.expires_at` (default 7 days); `POST /auth/logout` revokes only the current token.
* `sessionCookie` + `xsrfToken`: web session mode. Call `GET /sanctum/csrf-cookie`, then log in with the `X-XSRF-TOKEN` header; later state-changing requests need that header or return `419`. The login response never contains a token.
* `POST /auth/login` is the only public API operation (`security: []`). There is no registration endpoint.

Swagger UI's *Authorize* button accepts a bearer token. "Try it out" sends requests to the same origin as the documentation (`servers: /api/v1`). Browser sessions are easiest to exercise from the Flutter web app.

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
