# Zylu Employee Management System

> **Status:** Phase 1 (specification) — awaiting approval. Sections marked _TBD (Mx)_ are completed in the named milestone. This file is currently an **outline**.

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
| Backend | PHP 8.6, Laravel 13, Sanctum 4 |
| Database | MySQL (utf8mb4) |
| Tests | PHPUnit ^13.4 (see [PLATFORM_CONFIGURATION §1.3](docs/PLATFORM_CONFIGURATION.md#13-decision-record-phpunit-version-phase-1-review-item-8)), flutter_test, bloc_test, mocktail, integration_test |

## 3. Repository layout
```text
backend/   Laravel API (Domain / Application / Infrastructure / Http)
frontend/  Flutter app (feature-first Clean Architecture)
docs/      PRD, requirements, API, database, architecture, security, platform, testing, roadmap, ADRs
```

## 4. Architecture at a glance
_Summary diagram and link to [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). TBD (M11)._

## 5. Prerequisites
PHP ≥ 8.3 (8.6 verified), Composer 2, MySQL 8+, Flutter 3.47+, Android SDK, Chrome, and Xcode for iOS. Details: [docs/PLATFORM_CONFIGURATION.md](docs/PLATFORM_CONFIGURATION.md).

## 6. Backend setup
_TBD (M1–M6):_ clone → `cp .env.example .env` → `composer install` → `php artisan key:generate` → create databases → `php artisan migrate --seed` → `php artisan serve`.

## 7. Frontend setup
_TBD (M7):_ `flutter pub get` → run with `--dart-define-from-file=config/dev.<platform>.json`. Notes for the Android emulator (`10.0.2.2`), iOS simulator, Web (`--web-port=8080`) and physical devices (`adb reverse`).

## 8. Running tests
_TBD:_ `php artisan test`, `vendor/bin/pint --test`, `vendor/bin/phpstan analyse`, `flutter analyze`, `flutter test`, `flutter test integration_test`. Strategy: [docs/TESTING_STRATEGY.md](docs/TESTING_STRATEGY.md).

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
