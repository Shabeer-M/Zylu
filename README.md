# Zylu Employee Management System

> **Status:** M1–M11 and the UI redesign are merged into `main` (PR #4). The work on the `feat/swagger-admin-dashboard-deployment` branch adds Swagger/OpenAPI documentation, the admin dashboard with department management, deployment templates and docs; it is awaiting review and is not merged.
> - **Verified:** backend tests, Flutter tests, a live API run, and the web app in headless Chrome (dashboard, departments, profile, API docs, deep links).
> - **Not verified:** Android emulator/device runs and iOS (no Xcode); no deployment has been made anywhere (see [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)).

A Flutter (Android, iOS, Web) + Laravel 13 + MySQL employee directory. **Active employees with more than five calendar years of service are highlighted in green**, with an accessible "More than 5 years" badge. The backend owns the rule. See [ADR-002](docs/adr/ADR-002-employee-highlighting-rule.md).

## Contents
1. Features
2. Tech stack
3. Repository layout
4. Architecture at a glance
5. Prerequisites
6. Backend setup
7. Frontend setup (Android / iOS / Web)
8. Running tests
9. API reference
10. Configuration reference
11. AI-native development process
12. Known limitations
13. API documentation (Swagger / OpenAPI)
14. Admin dashboard
15. Production deployment
16. Screenshots

## 1. Features
- Sanctum login and logout (bearer tokens on mobile, HttpOnly session cookie on web)
- Employee list with search, status, department and long-service filters, and pagination
- Green highlight + badge for active employees with more than 5 calendar years (strict, leap-day aware)
- Admin dashboard: headline figures, recently joined employees and department management (create, edit, delete with conflict handling)
- Swagger UI and an OpenAPI 3 document for the whole API (`/api/documentation`, `/api/openapi.json`)
- Employee details, create, edit, hard delete with confirmation
- Redesigned, white-first interface built on a central design system (tokens, shared components, animated list, illustrated empty, loading and error states), with adaptive navigation: top bar on phones, rail on tablets, sidebar on desktop
- Summary cards (total, active, inactive, long-service) taken from API totals
- Responsive layouts for phone, tablet and desktop web; reduced-motion aware

## 2. Tech stack
| Layer | Technology |
|---|---|
| Frontend | Flutter 3.47 / Dart 3.13, flutter_bloc, get_it, Dio, Equatable, go_router |
| Backend | PHP 8.6, Laravel 13.44, Sanctum 4.5 |
| Database | MySQL (utf8mb4) |
| Tests & quality | PHPUnit 13.4 (see [PLATFORM_CONFIGURATION §1.3](docs/PLATFORM_CONFIGURATION.md#13-decision-record-phpunit-version-phase-1-review-item-8)), Larastan 3.15 (level 6), Pint 1.32; flutter_test, bloc_test, mocktail, integration_test |

## 3. Repository layout
```text
backend/   Laravel API (Domain / Application / Infrastructure / Http)
frontend/  Flutter app (feature-first Clean Architecture)
docs/      PRD, requirements, API, database, architecture, security, platform, testing, roadmap, ADRs
```

## 4. Architecture at a glance
```text
Flutter app (presentation: pages + widgets + BLoC)
   │  use cases (domain)  →  repository interfaces (domain)
   ▼
data layer: repositories + remote data sources + Dio  ──HTTP /api/v1──►  Laravel
                                                                          Http → Application → Domain
                                                                          Infrastructure (Eloquent, Sanctum, clock) → MySQL
```

- **Backend:** Domain (pure PHP) → Application → Infrastructure → Http; the long-service rule lives only in the domain.
- **Frontend:** feature-first Clean Architecture (`auth`, `departments`, `employees`), BLoC for state, `get_it` for DI, `go_router` for navigation.
- **Design system** (`frontend/lib/core/theme/`, `frontend/lib/core/widgets/`): `AppColors`, `AppTypography`, `AppSpacing`, `AppRadius`, `AppShadows`, `AppAnimations`, `AppTheme`, plus the shared component library. An architecture test blocks hard-coded colors and date arithmetic in feature code.

Full detail: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## 5. Prerequisites
PHP **≥ 8.4.1, < 9** (8.6 verified; `composer.json` requires `^8.4.1` because the locked Symfony 8 runtime packages and PHPUnit 13 need PHP 8.4.1+, even though Laravel 13 itself allows 8.3), Composer 2, MySQL 8+, Flutter 3.47+, Android SDK, Chrome, and Xcode for iOS. Details: [docs/PLATFORM_CONFIGURATION.md](docs/PLATFORM_CONFIGURATION.md).

## 6. Backend setup

Requirements verified for M1: PHP **8.6.0** (extensions bcmath, ctype, curl, fileinfo, intl, mbstring, openssl, pdo_mysql, tokenizer, xml), Composer **2.11**, MySQL server running locally (**26.10.0** verified). Node.js is **not** needed: the backend is API-only.

```bash
cd backend
composer install
cp .env.example .env          # local only, git-ignored
php artisan key:generate
```

Key `.env` settings (full template: `backend/.env.example`; rationale: [PLATFORM_CONFIGURATION §2](docs/PLATFORM_CONFIGURATION.md#2-backend-environment)):

| Key | Value | Why |
|---|---|---|
| `BUSINESS_TIMEZONE` | `Asia/Kolkata` | Defines "today" for the highlighting rule. Must be a valid IANA zone, otherwise the app fails at boot. |
| `config('app.timezone')` | `UTC` (fixed in `config/app.php`) | All stored timestamps are UTC. |
| `DB_DATABASE` / `DB_USERNAME` | `zylu_ems` / `zylu` | `DB_PASSWORD` is set locally and never committed. |
| `DB_COLLATION` / `DB_TIMEZONE` | `utf8mb4_0900_ai_ci` / `+00:00` | Case- and accent-insensitive search and uniqueness; UTC session even though the local MySQL runs in IST. |
| `SESSION_DRIVER` / `CACHE_STORE` | `database` / `database` | Sanctum SPA sessions and rate limiting without Redis. |
| `QUEUE_CONNECTION` | `sync` | No queued work (no job tables). |

**Database status (M1, verified 2026-12-01).**
- Two local MySQL databases exist: `zylu_ems` (application) and `zylu_ems_testing` (automated tests). Both use `utf8mb4` / `utf8mb4_0900_ai_ci`.
- The application connects as the local MySQL user `zylu@localhost`. It holds only data and schema privileges on these two databases and no global privileges.
- Both databases passed a migration round-trip (`migrate` → `migrate:rollback` → `migrate`) and hold `users`, `sessions`, `cache`, `cache_locks`, `personal_access_tokens` and `migrations`.
- Sanctum's `GET /sanctum/csrf-cookie` was verified: **HTTP 204**, an `XSRF-TOKEN` cookie readable by the web client, and an `HttpOnly` session cookie stored in the `sessions` table.
- `backend/.env` holds the **local credentials** (`DB_PASSWORD`) and is **git-ignored**. Never commit it.

To set up a new machine, create the same databases and user with your own password (SQL in the M1 entry of `AI_DEVELOPMENT_LOG.md`), put that password in `backend/.env`, then run:

```bash
php artisan migrate              # users, sessions, cache, personal_access_tokens, departments, employees
php artisan db:seed              # 8 departments, 60 demo + 8 boundary employees; admin only if SEED_ADMIN_* set
```

**Re-running `db:seed` overwrites the demo data; it is not additive.** It creates no duplicate rows, because every seeder upserts by a natural key. But for every record it matches, it **replaces** what is there, including your manual edits:
- **Departments** (matched by name): the description is reset to the seeded text. A renamed seeded department is created again under its original name.
- **Demo employees `ZYL-0001`–`ZYL-0060`** (matched by code): every fixture field is replaced (name, email, phone, designation, department, status and joining date). Joining dates are offsets from the current business date, so they move forward each day you re-seed.
- **Boundary employees `BND-*`** (matched by code): every field is replaced and the joining dates are **recalculated from the current business date's highlight cutoff**, so these rows change whenever you re-seed on a different day.
- **Administrator** (matched by `SEED_ADMIN_EMAIL`, when configured): the name and password are reset to the configured values.

Rows the seeders don't know about (other codes, departments or users) are left untouched. Seeding can fail with a duplicate error if you've given another record an email that a seeded employee uses. Don't re-seed a database whose demo records you want to keep as edited.

**Never run `php artisan migrate:fresh` against `zylu_ems`.** It drops every table, and the built-in guard refuses it: `migrate:fresh`, `migrate:refresh`, `migrate:reset`, `migrate:rollback` and `db:wipe` only run when the effective target of the connection they use (including one chosen with `--database`) is a single MySQL `zylu_ems_testing` endpoint. Destructive resets belong to the testing database only, with the target pinned so an inherited `DB_URL` or `DB_DATABASE` cannot redirect it:

```bash
env -u DB_URL DB_CONNECTION=mysql DB_DATABASE=zylu_ems_testing \
    php artisan migrate:fresh --seed --env=testing --force
```

To provision the administrator, set `SEED_ADMIN_EMAIL` and a strong `SEED_ADMIN_PASSWORD` (at least 12 characters, no common words) in your local `backend/.env` before `db:seed`. Weak, default and whitespace-only passwords are refused. The email and name are trimmed, but the password is hashed exactly as configured. Quote it in `.env` if it deliberately starts or ends with spaces, because unquoted `.env` values are trimmed when loaded.

Run the API:

```bash
php artisan serve --host=127.0.0.1 --port=8000
curl -i http://127.0.0.1:8000/up                     # 200 health check
curl -i http://127.0.0.1:8000/api/v1/unknown         # 404 {"message": "...", "code": "NOT_FOUND"}
```

**Authentication (M4).** The endpoints are `POST /api/v1/auth/login`, `POST /api/v1/auth/logout` and `GET /api/v1/auth/me` (API_SPECIFICATION §4). Departments (M5) and employees (M6) follow.
- **Mobile (token mode):**
  - Log in without a web `Origin`, sending `device_name`.
  - The response contains a bearer token with `expires_at` = now + `AUTH_TOKEN_TTL_MINUTES` (default 7 days). Logging in again from the same device replaces that device's token.
  - Logout revokes only the current token.
- **Web (session mode):** from the `SANCTUM_STATEFUL_DOMAINS` origin, call `GET /sanctum/csrf-cookie` first, then log in with the `X-XSRF-TOKEN` header.
  - The response never contains a token.
  - Logout destroys the session and rotates the CSRF token.
  - A web-origin request that also carries a bearer token is refused with `401`.
- **Failed-login limit:** after 5 failed logins per email + IP within a minute, the next attempt returns `429` with `Retry-After`, without checking the password. A successful login clears the count.
- **No registration:** there is no registration route. Administrators come only from `AdminUserSeeder`.
- **Local `.env`:** add `CORS_ALLOWED_ORIGINS=http://localhost:8080` (see `.env.example`). Without it, no browser origin is allowed.

```bash
# token mode (as the mobile app does); needs a provisioned administrator
curl -s -X POST http://localhost:8000/api/v1/auth/login -H 'Accept: application/json' \
     -d email=admin@example.com -d password='…' -d device_name=cli
curl -s http://localhost:8000/api/v1/auth/me -H 'Accept: application/json' -H 'Authorization: Bearer <token>'
```

### Backend structure (M4)

```text
backend/
├── app/
│   ├── Domain/                                 pure PHP: no Laravel, Eloquent, Carbon or HTTP
│   │   ├── Shared/                             Time (CalendarDate, Clock, UtcTimestamp), Pagination (PageRequest,
│   │   │                                       PaginatedResult), Search (SearchTerm)
│   │   ├── Employee/                           Employee, EmploymentStatus, DepartmentRef, LongServiceHighlightPolicy,
│   │   │                                       EmployeeCriteria, HighlightFilter, EmployeeSort, EmployeeRepository, exceptions
│   │   └── Department/                         Department, DepartmentSummary, DepartmentCriteria, DepartmentSort,
│   │                                           DepartmentRepository, exceptions
│   ├── Application/                            BusinessDate, AssessLongServiceStatus (+ LongServiceStatus DTO),
│   │                                           Auth (Authenticator + LoginAttemptLimiter ports, Login/Logout/GetCurrentUser, DTOs)
│   ├── Infrastructure/
│   │   ├── Persistence/                        Models (Eloquent, incl. User with Sanctum HasApiTokens), Mappers, Repositories,
│   │   │                                       Support (LikePattern, ConstraintViolation)
│   │   ├── Auth/                               SanctumAuthenticator (the only Sanctum code), CacheLoginAttemptLimiter
│   │   ├── Time/SystemClock.php                current instant → Asia/Kolkata date (the only clock read)
│   │   └── Providers/DomainServiceProvider.php Clock, BusinessDate (scoped), policy, repositories, auth ports
│   ├── Http/                                   AuthController, LoginRequest, User/Login resources, ApiExceptionRenderer,
│   │                                           ForceJsonResponse, ResetBusinessDate, RejectBearerTokensOnStatefulRequests
│   └── Providers/AppServiceProvider.php        validates BUSINESS_TIMEZONE and AUTH_TOKEN_TTL_MINUTES; `api` limiter
├── config/                                     seeding.php (SEED_ADMIN_*), auth_tokens.php (token TTL), cors.php (allow-list)
├── database/
│   ├── migrations/                             users, cache, tokens, departments, employees
│   ├── factories/                              DepartmentModelFactory, EmployeeModelFactory
│   └── seeders/                                Admin, Department, Employee, BoundaryEmployee, Database
└── tests/                                      Unit, Feature (Api incl. V1/Auth, Auth, Database, Persistence, Time), Architecture, Support, Probes
```

**Long-service rule (ADR-002):** an employee is highlighted iff they are `active` **and** the business date (Asia/Kolkata) is strictly after their fifth calendar anniversary. A 29 February joiner's anniversary is 28 February in non-leap years. The database filter cutoff (M6) is `today − 5 years`, with 29 February rolling to 1 March. Persistence is in place (M3); the API arrives in M5–M6.

## 7. Frontend setup

Flutter 3.47 / Dart 3.13 (from `frontend/`). The API must be running on port 8000 (§6). Configuration comes only from `--dart-define-from-file`; the app stops at startup if it's missing (PLATFORM_CONFIGURATION §3).

```bash
cd frontend
flutter pub get

# Web (Chrome). Fixed port 8080, and always open http://localhost:8080 (not 127.0.0.1),
# so the session cookie is same-site.
flutter run -d chrome --web-port=8080 --dart-define-from-file=config/dev.web.json

# Android emulator (the API is reached through 10.0.2.2)
flutter run -d emulator-5554 --dart-define-from-file=config/dev.android.json

# Physical Android device over USB, with no IP address needed
adb reverse tcp:8000 tcp:8000
flutter run -d <device-id> --dart-define-from-file=config/dev.android-device.json

# iOS simulator: configured, NOT verified here (requires Xcode)
flutter run -d "iPhone 16" --dart-define-from-file=config/dev.ios.json
```

**Build modes (web).** The API URL is compiled in. A **release** build deliberately requires an `https` `API_BASE_URL` (`config/prod.example.json` is the template); it refuses `http` and shows a "The app is not configured correctly" screen instead of starting. Do not weaken this to test locally. Use a profile build for local checks against `http://localhost:8000`:

```bash
# Development: hot reload, http API allowed
flutter run -d chrome --web-port=8080 --dart-define-from-file=config/dev.web.json

# Local visual checks of an optimised build against the http dev API: use profile, not release
flutter build web --profile --dart-define-from-file=config/dev.web.json
# serve build/web on http://localhost:8080 with any static server that falls back to index.html

# Release: needs an https API (copy config/prod.example.json to an untracked file and edit it)
flutter build web --release --dart-define-from-file=config/prod.json
```

`flutter build web --release --dart-define-from-file=config/dev.web.json` still compiles, but the resulting bundle shows the configuration error screen when opened, because `dev.web.json` uses `http`. That is the intended behaviour. A static server used for deep links must serve `index.html` for unknown paths (the app uses path URLs).

**Backend `.env` for the web client:** `SANCTUM_STATEFUL_DOMAINS=localhost:8080` and `CORS_ALLOWED_ORIGINS=http://localhost:8080`.

**How each client authenticates:**
- **Web:** Sanctum cookie session with CSRF. The web client never sends `device_name`, never stores a token, and treats a token in the login response as a misconfiguration.
- **Android and iOS:** bearer tokens kept only in the Keychain or Keystore (`flutter_secure_storage`), with a stable per-install `device_name`.

**Highlighting:** the app shows the API's `is_highlighted` and `years_of_service`. It never computes them; an architecture test forbids date arithmetic in the employees feature.

**What the app does:**
- login, with the session restored on start;
- an employee list with debounced search, status, department and "More than 5 years" filters, sorting, infinite scroll and a "Load more" fallback, and pull to refresh;
- cards on phones and tablets, and a table on wide screens;
- details, create and edit (server field errors are shown on their fields), and permanent delete after confirmation;
- logout;
- a return to login with a message on any 401;
- deep links that survive a browser refresh: every screen has its own URL (`/employees`, `/employees/new`, `/employees/:id`, `/employees/:id/edit`), the address bar follows in-app navigation, browser back and forward work, and an unauthenticated visit to any of them goes to `/login?from=…` and returns there after sign-in;
- a clear configuration error screen when the build configuration is invalid (never a blank page).

**Interface.** White-first, minimalist, light theme only. Employee directory: header with refresh and *Add employee*, four summary cards, search, filters, sorting, then a list (phones), grid (tablets) or table (wide screens) with a staggered entrance, smooth insert and remove, skeleton loading, hover and press feedback, and illustrated empty, error and offline states. Filters are inline on large screens and open in a bottom sheet on phones. Animations are disabled when the operating system asks for reduced motion.

## 8. Running tests

Backend (from `backend/`):

```bash
composer test                           # clears cached config, then runs all suites
vendor/bin/phpunit                    # all suites: Unit, Feature, Architecture
vendor/bin/phpunit --testsuite=Architecture --display-skipped
vendor/bin/pint --test                # code style (laravel preset)
vendor/bin/phpstan analyse            # Larastan, level 6 (if it runs out of memory: composer analyse)
composer validate --strict
```

- **The test database is forced and guarded.** `phpunit.xml` forces `DB_CONNECTION=mysql` and `DB_DATABASE=zylu_ems_testing`, so exported variables can't redirect the suite. `Tests\TestCase` also refuses to run unless the effective database is exactly `zylu_ems_testing` and configuration isn't cached (`php artisan config:clear` if it is).
- **Without `DB_PASSWORD`**, every database test (the M3 persistence suites use `RefreshDatabase`) is **skipped** with that reason, after the safety guard has run. Everything else runs.
- Tests use `.env.testing`, which points at MySQL `zylu_ems_testing` and never SQLite. The committed `.env.testing` deliberately contains **no password**, so **database tests require `DB_PASSWORD` to be exported in the shell**. To run the database tests, export the password from your ignored `backend/.env` before `vendor/bin/phpunit`:

  ```bash
  export DB_PASSWORD="$(php -r 'require "vendor/autoload.php"; echo Dotenv\Dotenv::parse(file_get_contents(".env"))["DB_PASSWORD"] ?? "";')"
  ```

  This parses `.env` with phpdotenv, the parser Laravel uses, so quoted values, spaces, `#` and `$` come out exactly as Laravel reads them. The value is never printed. Avoid ad-hoc `sed`/`grep` extraction, which keeps the surrounding quotes and any inline comment. A variable already in the environment takes precedence over `.env.testing`.
- Architecture guards are **mandatory**: a missing Domain, Application, Infrastructure or Http layer fails the suite. Nothing is skipped for a missing directory.
- In agent environments, `laravel/pao` prints PHPUnit results as compact JSON. In a normal terminal, output is the standard PHPUnit format.

Flutter (from `frontend/`):

```bash
flutter analyze                       # lints, must report no issues
flutter test                          # unit, BLoC, widget and architecture tests (host)

# End-to-end against a running, seeded API with a provisioned administrator:
# login → highlighted boundary rows → create → edit → delete → logout.
# Credentials are passed on the command line only and are never committed.
flutter test integration_test -d emulator-5554 --dart-define-from-file=config/dev.android.json \
  --dart-define=E2E_ADMIN_EMAIL=admin@example.com --dart-define=E2E_ADMIN_PASSWORD='…'
```

For a disposable end-to-end environment, seed the **testing** schema with the documented reset command (§6), with `SEED_ADMIN_EMAIL` and `SEED_ADMIN_PASSWORD` exported. Then serve the API with `DB_DATABASE=zylu_ems_testing`. This leaves your development data untouched. Strategy: [docs/TESTING_STRATEGY.md](docs/TESTING_STRATEGY.md).

## 9. API reference
[docs/API_SPECIFICATION.md](docs/API_SPECIFICATION.md). Base path `/api/v1`.

## 10. Configuration reference
Backend `.env` keys (`BUSINESS_TIMEZONE`, Sanctum, CORS, session) and Flutter `--dart-define` keys (`APP_ENV`, `API_BASE_URL`). See [docs/PLATFORM_CONFIGURATION.md](docs/PLATFORM_CONFIGURATION.md).

## 11. AI-native development process
Built with Claude Code as the primary coding agent under specification-driven development and human approval gates. Full record: [AI_DEVELOPMENT_LOG.md](AI_DEVELOPMENT_LOG.md). Process: [docs/ROADMAP.md](docs/ROADMAP.md).

## 12. Known limitations
13. API documentation (Swagger / OpenAPI)
14. Admin dashboard
15. Production deployment
16. Screenshots
- Single Administrator role by design. No registration, as accounts are seeded or operator-provisioned.
- Departments are managed from the dashboard (and the API). There are no administrator-management screens or endpoints by design: one administrator role, provisioned by an operator ([docs/ARCHITECTURE_DECISIONS.md](docs/ARCHITECTURE_DECISIONS.md) AD-3).
- **Hosting:** nothing is deployed. The free-hosting assessment finds no always-on, persistent-MySQL, zero-cost option without caveats ([docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)); the Docker/Render files are untested templates.
- **iOS:** a supported target platform, but **not verified** in this assessment. Xcode was not available, so iOS verification is pending an environment with Xcode installed.
- **Search:** contains-search uses `LIKE` (fine for about 10k rows; FULLTEXT is the upgrade path).
- **Tokens:** they last 7 days with no refresh token, so mobile users sign in again after expiry.
- **Failed-login limit:** it is per email + IP, so password spraying across many emails is limited only per email. Behind a proxy, configure trusted proxies.
- **Web end to end:** the Flutter `integration_test` run needs a chromedriver matching the installed Chrome, which wasn't available, so that script has **never been run**. Instead, the web app was driven in headless Chrome over the DevTools protocol (login, directory at several widths, details, edit, deep links, refresh, back and forward), plus the API smoke test and widget tests. Hover, keyboard focus and a full create/edit/delete cycle were not exercised in a browser.
- **Android and iOS:** no emulator or device run has been performed; Android was blocked by disk space during development and iOS by the lack of Xcode. Only host-run tests cover shared code.
- **Branches:** `main` holds M1–M3. M4 onward and the redesign are on local branches (`feat/backend-auth` … `feat/ui-redesign`) that stack linearly, so merging `feat/ui-redesign` (or each branch in order) brings in all of it.
- **Re-seeding:** it overwrites the demo data (§6). Never run `migrate:fresh` on the development database; the guard refuses it.

## 13. API documentation (Swagger / OpenAPI)

Start the API (§6) and open **<http://localhost:8000/api/documentation>** (Swagger UI) or **<http://localhost:8000/api/openapi.json>** (raw OpenAPI 3 document). The source is [`backend/resources/openapi/openapi.yaml`](backend/resources/openapi/openapi.yaml); the page needs no internet access.

* All 15 operations are documented with parameters, schemas, examples, authentication (mobile bearer token and web session + CSRF) and error codes.
* Tests keep it honest: every registered route must be documented, security must match the middleware, there must be no secrets, and real responses must validate against the schemas.
* Set `API_DOCS_ENABLED=false` to return 404 for both routes.

**"Try it out" and authentication.** Swagger UI cannot try both authentication methods in every deployment:
* **Bearer token** works when Swagger is served from an origin that is *not* in `SANCTUM_STATEFUL_DOMAINS` (typical local development: API and Swagger on `localhost:8000`, web app on `localhost:8080`). Log in with a `device_name`, paste the token into *Authorize*.
* **In the recommended single-origin deployment** the web app and Swagger share one stateful host, so every Swagger request is stateful and a bearer token is **rejected with 401** (a deliberate security decision, `RejectBearerTokensOnStatefulRequests`; it is not relaxed). Test bearer authentication there with an external client such as curl or Postman, which sends no `Origin`/`Referer`, or against a non-stateful local/staging copy.
* **Web session + CSRF** is exercised by the Flutter web app; the flow and the `curl` equivalent are in [docs/API_DOCUMENTATION.md](docs/API_DOCUMENTATION.md#trying-requests-try-it-out-what-works-where).

Details: [docs/API_DOCUMENTATION.md](docs/API_DOCUMENTATION.md).

## 14. Admin dashboard

The dashboard is part of the Flutter app. Sign in (web: <http://localhost:8080>, see §7) and you land on **/dashboard**.

| Area | Route |
|---|---|
| Dashboard (figures, recently joined) | `/dashboard` |
| Employees | `/employees` |
| Departments (create, edit, delete) | `/departments` |
| API documentation | `/api-docs` |
| Profile / sign out | `/profile` |

**Admin provisioning.** There is no registration. Set `SEED_ADMIN_EMAIL` and a strong `SEED_ADMIN_PASSWORD` in your local `backend/.env` and run `php artisan db:seed --class=AdminUserSeeder` (§6). On a hosted database run only that seeder, then remove the variables.

The dashboard figures come from one backend request, `GET /api/v1/dashboard/summary`; the app never computes eligibility. Details: [docs/ADMIN_DASHBOARD.md](docs/ADMIN_DASHBOARD.md).

## 15. Production deployment

[docs/DEPLOYMENT.md](docs/DEPLOYMENT.md) contains the free-hosting comparison, the recommended architecture (one origin: Laravel serves the Flutter web build), the environment checklist ([`backend/.env.production.example`](backend/.env.production.example)), database setup, build and deploy steps, health checks, backups and rollback.

Key environment variables for production (placeholders only; set them in the host's secret manager):

| Variable | Purpose |
|---|---|
| `APP_ENV=production`, `APP_DEBUG=false`, `APP_KEY`, `APP_URL` | Application identity and safety |
| `DB_*`, `MYSQL_ATTR_SSL_CA` | Database connection (TLS) |
| `SESSION_SECURE_COOKIE=true`, `SESSION_SAME_SITE=lax`, `SANCTUM_STATEFUL_DOMAINS` | Web authentication cookies |
| `CORS_ALLOWED_ORIGINS` | Only for a separately hosted web app |
| `TRUSTED_PROXIES` | Real client IP and HTTPS behind a host's proxy (real environment variable) |
| `WEB_APP_PATH` | Serve the Flutter web build from the API origin |
| `API_DOCS_ENABLED` | Publish or hide Swagger UI |

**Build modes (Flutter).** Release builds require an `https` `API_BASE_URL` (copy `frontend/config/prod.example.json` to an untracked `prod.json`); the app shows a configuration error screen otherwise.

## 16. Screenshots

Captured in headless Chrome against the local API with demo data (not on Android or iOS).

| | |
|---|---|
| ![Dashboard](docs/screenshots/dashboard-desktop.png) | ![Departments](docs/screenshots/departments-desktop.png) |
| ![Dashboard on a phone](docs/screenshots/dashboard-phone.png) | ![Departments on a phone](docs/screenshots/departments-phone.png) |
| ![Department form](docs/screenshots/department-form.png) | ![Profile](docs/screenshots/profile.png) |
| ![Swagger UI](docs/screenshots/swagger-ui.png) | ![Dashboard on a tablet](docs/screenshots/dashboard-tablet.png) |
