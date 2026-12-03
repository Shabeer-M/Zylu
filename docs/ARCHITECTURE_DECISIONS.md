# Architecture decisions: dashboard, documentation and deployment (2026-12-03)

These records extend the ADRs in [adr/](adr/). Each states the context, the decision and what it costs.

## AD-1: Hand-written OpenAPI served by Laravel

* **Context.** The API needed browsable, accurate documentation. Options: l5-swagger (annotations), Scramble (inference), or a hand-written specification.
* **Decision.** Hand-write `openapi.yaml`, serve it at `/api/openapi.json`, and serve Swagger UI from the `swagger-api/swagger-ui` composer package at `/api/documentation`. Contract tests compare the document with the registered routes and with real responses.
* **Consequences.** No annotations in the HTTP layer and no CDN. The cost is manual editing, which the tests make safe: an undocumented route or a drifting schema fails the suite. The routes live in `routes/docs.php` outside the `api` middleware group (no session, CSRF, rate limit or JSON forcing for HTML/JS/CSS), and `API_DOCS_ENABLED=false` returns 404.

## AD-2: One dashboard endpoint instead of six requests

* **Context.** The overview needs totals, counts by status, a long-service count, a department total and recent joiners. Existing endpoints could supply them through about eight requests, each reading its own business date.
* **Decision.** Add `GET /api/v1/dashboard/summary`, built from existing use cases (`ListEmployees`) plus a new `count()` on the employee and department repositories. No migration, no stored derived values.
* **Consequences.** One request, one business date, a fixed number of queries (a test proves it does not grow with data). The long-service count uses the policy cutoff, identical to `highlighted=true`, so ADR-002 holds. The older `EmployeeSummaryBloc` (four one-row requests) was **kept on purpose**: it is not unused. The employee directory's header cards (`EmployeeSummaryBar`, keys `stat-*`) are driven by it and its refresh is tied to the directory's own refresh and pull-to-refresh; its tests and the page tests depend on it. The two overlap only in what they count: the dashboard endpoint also returns the department total and the recent joiners, which the directory does not need, so pointing the directory at it would fetch more than it shows and mean rewriting the directory's page tests, a refactor outside this change. If the directory header is ever moved to the dashboard endpoint, `EmployeeSummaryBloc`, `GetEmployeeSummary` and `EmployeeRepository.getSummary` can be deleted together. An architecture test fails if the BLoC ever stops being referenced by the directory, so it cannot linger as dead code.

## AD-3: No administrator-management API

* **Context.** The brief allowed administrator management only "if supported securely" and asked to keep the single-administrator model unless there was a strong reason.
* **Decision.** Do not add administrator CRUD. Provisioning stays an operator action (`AdminUserSeeder`); the dashboard shows the current administrator from `/auth/me`.
* **Consequences.** No privilege-escalation surface, no new tables, no audit-log requirement. The cost is that adding or removing an administrator needs shell access to the deployment. If that becomes a requirement it needs its own design: roles or a "last administrator" rule, an audit trail and a password-reset flow (a schema change to be approved first).

## AD-4: Department management reuses the existing API

* **Decision.** The departments screen uses the existing CRUD endpoints. The UI explains the "department in use" rule up front, while the server remains the authority (409).
* **Consequences.** No backend change for departments. The dropdown source (`getAll`) and the management list (`list`, paged) stay separate repository calls so the dropdowns never depend on page size.

## AD-5: Same-origin web deployment

* **Context.** The web client uses an HttpOnly session cookie + CSRF. Free hosts put the API and a static site on different shared domains, which makes the cookie cross-site.
* **Decision.** Add an opt-in `WEB_APP_PATH`: Laravel serves the Flutter build and returns `index.html` for deep links, never for `/api` or `/sanctum`. Add `TRUSTED_PROXIES` so the login throttle and HTTPS detection work behind a host's proxy.
* **Consequences.** One origin, no CORS, first-party cookies, one deployable. The web app is released together with the API. Unset, nothing changes.

## AD-6: Navigation grows to five areas

* **Decision.** Sidebar and rail list Dashboard, Employees, Departments, API documentation and Profile; phones get a bottom bar with the four daily areas. Signed-in administrators land on `/dashboard`.
* **Consequences.** `ResponsiveScaffold` takes a `ShellSection`; sub-pages (details, forms) keep a back bar and hide the bottom bar. The sidebar and rail scroll on very short windows instead of overflowing.

## AD-7: Free hosting is a demo-grade option

* **Decision.** Document Render (web service) + TiDB Cloud Starter as the closest zero-cost setup and Oracle Always Free as the always-on alternative, with their limits; deploy nothing. See [DEPLOYMENT.md](DEPLOYMENT.md).
* **Consequences.** Cold starts, quotas and an unverified TiDB compatibility are accepted for a demo; production use needs paid hosting or the Oracle route.

## AD-8: Deployment hardening (pre-PR review)

* **Container filesystem.** Laravel's writable directories are created by the Dockerfile *and* the entrypoint, because `.dockerignore` removes `storage/framework` and `storage/logs` from the build context. They are owned by `www-data` with group access only; nothing is world-writable.
* **Apache.** Its configuration lives in `deploy/apache/` and sets `DocumentRoot` to `public/` with `AllowOverride All` (without it Laravel's `.htaccess` is ignored and only `/` works), denies dotfiles, disables listings and listens on `$PORT`. It was exercised against a real Apache 2.4 with a negative control.
* **Web app serving.** Dotfiles, traversal and symlinks leaving the build directory are 404. Entry points are `no-cache`, content-hashed files are `immutable`, other files are revalidated.
* **Proxy trust.** `TRUSTED_PROXIES=private` replaces `*` in the templates: only private-network peers may set forwarded headers, so a direct request cannot forge its IP to evade the login throttle. Render's real proxy address is unverified and must be checked after deployment (DEPLOYMENT.md 4.1).
* **Build inputs.** The only Docker build input is the public `API_BASE_URL` (validated as https); there is no build-time secret, and Render supplies it as a build argument. Flutter 3.47.9 is checked out from its git tag and verified.
* **Unknown POSTs.** The SPA catch-all (GET only) made `POST /unknown` a 405; it is a 404 again for non-API paths, while real GET routes (`/up`, `/api/...`) keep their 405.
* **Swagger.** `RejectBearerTokensOnStatefulRequests` is unchanged. Documentation now states that bearer *Try it out* works only from a non-stateful origin and gives safe alternatives.

