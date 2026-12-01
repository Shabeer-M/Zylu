# Zylu Employee Management System

> **Status:** Phase 1 specification approved and published. **M1 (backend foundation)** is complete on `feat/backend-foundation`, including MySQL setup and verification, and is awaiting PR review. Sections marked _TBD (Mx)_ are completed in the named milestone.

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

## 1. Features
- Sanctum login and logout (bearer tokens on mobile, HttpOnly session cookie on web)
- Employee list with search, status, department and long-service filters, and pagination
- Green highlight + badge for active employees with more than 5 calendar years (strict, leap-day aware)
- Employee details, create, edit, hard delete with confirmation
- Responsive layouts for phone, tablet and desktop web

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
_Summary diagram and link to [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). TBD (M11)._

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
php artisan migrate              # users, sessions, cache, personal_access_tokens
```

Run the API:

```bash
php artisan serve --host=127.0.0.1 --port=8000
curl -i http://127.0.0.1:8000/up                     # 200 health check
curl -i http://127.0.0.1:8000/api/v1/unknown         # 404 {"message": "...", "code": "NOT_FOUND"}
```

At M1 the API has **no business endpoints**. They arrive with authentication (M4), departments (M5) and employees (M6).

### Backend structure (M1)

```text
backend/
├── app/
│   ├── Http/
│   │   ├── Controllers/Controller.php          base controller (no endpoints yet)
│   │   ├── Exceptions/ApiExceptionRenderer.php exception → JSON error envelope for api/*
│   │   ├── Middleware/ForceJsonResponse.php    every /api request expects JSON
│   │   └── Responses/ApiErrorResponse.php      {message, code, errors?} builder
│   ├── Models/User.php                         Sanctum HasApiTokens (moves to Infrastructure in M4)
│   └── Providers/AppServiceProvider.php        validates BUSINESS_TIMEZONE at boot
├── bootstrap/app.php                           api routing, ForceJsonResponse, renderer registration
├── config/                                     app.business_timezone, MySQL collation/timezone, sanctum
├── database/migrations/                        users+sessions, cache, personal_access_tokens
├── routes/api.php                              /api/v1 group (empty until M4)
└── tests/
    ├── Unit/Http/                              renderer mapping rules (no framework boot)
    ├── Feature/Api/                            JSON error handling through the HTTP kernel
    ├── Feature/Configuration/                  timezone and database configuration
    └── Architecture/                           layer guards + token-based SourceScanner
```

`app/Domain`, `app/Application` and `app/Infrastructure` are created in M2–M4 (see [ARCHITECTURE.md §3](docs/ARCHITECTURE.md#3-backend-laravel-13-php-86)).

## 7. Frontend setup
_TBD (M7):_ `flutter pub get` → run with `--dart-define-from-file=config/dev.<platform>.json`. Notes for the Android emulator (`10.0.2.2`), iOS simulator, Web (`--web-port=8080`) and physical devices (`adb reverse`).

## 8. Running tests

Backend (from `backend/`):

```bash
vendor/bin/phpunit                    # all suites: Unit, Feature, Architecture
vendor/bin/phpunit --testsuite=Architecture --display-skipped
vendor/bin/pint --test                # code style (laravel preset)
vendor/bin/phpstan analyse            # Larastan, level 6
composer validate --strict
```

- **The test database is forced and guarded.** `phpunit.xml` forces `DB_CONNECTION=mysql` and `DB_DATABASE=zylu_ems_testing`, so exported variables can't redirect the suite. `Tests\TestCase` also refuses to run unless the effective database is exactly `zylu_ems_testing` and configuration isn't cached (`php artisan config:clear` if it is).
- **Without `DB_PASSWORD`**, the few tests that open a real connection are **skipped** with that reason; everything else runs.
- Tests use `.env.testing`, which points at MySQL `zylu_ems_testing` and never SQLite. The committed `.env.testing` deliberately contains **no password**, so **database tests require `DB_PASSWORD` to be exported in the shell**. The M1 tests do not touch the database. From M3 onward, run for example `export DB_PASSWORD="$(sed -n 's/^DB_PASSWORD=//p' .env)"` before `vendor/bin/phpunit`. A variable already in the environment takes precedence over `.env.testing`.
- Architecture guards for layers that do not exist yet (Domain, Application) report **skipped** with the milestone that introduces them.
- In agent environments, `laravel/pao` prints PHPUnit results as compact JSON. In a normal terminal, output is the standard PHPUnit format.

Flutter: _TBD (M7)._ Strategy: [docs/TESTING_STRATEGY.md](docs/TESTING_STRATEGY.md).

## 9. API reference
[docs/API_SPECIFICATION.md](docs/API_SPECIFICATION.md). Base path `/api/v1`.

## 10. Configuration reference
Backend `.env` keys (`BUSINESS_TIMEZONE`, Sanctum, CORS, session) and Flutter `--dart-define` keys (`APP_ENV`, `API_BASE_URL`). See [docs/PLATFORM_CONFIGURATION.md](docs/PLATFORM_CONFIGURATION.md).

## 11. AI-native development process
Built with Claude Code as the primary coding agent under specification-driven development and human approval gates. Full record: [AI_DEVELOPMENT_LOG.md](AI_DEVELOPMENT_LOG.md). Process: [docs/ROADMAP.md](docs/ROADMAP.md).

## 12. Known limitations
- Single Administrator role by design. No registration, as accounts are seeded or operator-provisioned.
- Departments are managed through the API. The Flutter app uses them read-only.
- **iOS:** a supported target platform, but **not verified** in this assessment. Xcode was not available, so iOS verification is pending an environment with Xcode installed.
- _TBD (M11):_ contains-search is not full-text, and so on.
