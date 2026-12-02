# Platform & Environment Configuration

| | |
|---|---|
| Status | Draft. Updated for Phase 1 review C3, C5–C8 (2026-12-01). Implemented through M11 and the UI redesign on the local branch chain; no formal final approval is recorded in this repository, so the status stays Draft pending human review (2026-12-02). |
| Last verified | 2026-12-01 (read-only inspection of this machine and the package registries, plus dependency-resolution dry runs in a scratch directory) |

## 1. Toolchain: verified versions

Checked with `php -v`, `php -m`, `composer --version`, `flutter --version`, `flutter doctor`, `mysqladmin ping` and `SELECT VERSION()`. Package versions were queried from Packagist and pub.dev. Nothing was installed or changed.

| Tool | Installed | Requirement | Status |
|---|---|---|---|
| PHP | **8.6.0** (Homebrew, NTS) | Project: **`^8.4.1`** (Laravel 13 alone allows `^8.3`; see §1.4) | ✅ Laravel 13.x CI includes PHP 8.6 (with PHPUnit 13.3) |
| PHP extensions | bcmath, ctype, curl, fileinfo, intl, mbstring, openssl, pdo_mysql, tokenizer, xml (+ sqlite) | Laravel 13 + MySQL | ✅ |
| Composer | **2.11.3** | 2.x | ✅ |
| MySQL server | **26.10.0**, running on `127.0.0.1:3306` (brew service), InnoDB, `utf8mb4_0900_ai_ci`, system time zone IST | Laravel MySQL driver | ✅ running. ⚠ newer than the versions Laravel documents (see §1.2). |
| Flutter | **3.47.9** stable | — | ✅ |
| Dart | **3.13.7** | Packages below need ≤ `^3.13.0` | ✅ |
| Android toolchain | SDK 36.1.0 | — | ✅ |
| Chrome (Web) | available | — | ✅ |
| Xcode (iOS) | **Not installed** (Command Line Tools only) | Required to build or run iOS | ❌ see §1.2 |
| Docker / Laravel installer | Not installed | Not required (we use `composer create-project`) | — |
| Node | 26.5.0 | Not required (API-only Laravel, no Vite build) | — |

### 1.1 Planned dependency versions

**Backend** (`composer.json`):

| Package | Version | Note |
|---|---|---|
| `laravel/framework` | `^13.44` (skeleton `laravel/laravel` 13.11) | latest stable 13.44.1 |
| `laravel/sanctum` | `^4.5` | supports `illuminate ^12 \| ^13` |
| `nesbot/carbon` | `^3.8` (framework dependency) | Used in Infrastructure only, not in the Domain |
| `phpunit/phpunit` (dev) | **`^13.4`** (skeleton ships `^12.5.12`) | Evidence-based change, not a blind override. See the decision record in §1.3. Needs PHP ≥ 8.4.1. |
| `laravel/pint` (dev) | `^1.32` | Code style |
| `larastan/larastan` (dev) | `^3.15` | Static analysis, level 6 |
| `mockery/mockery`, `fakerphp/faker` (dev) | skeleton defaults | |

Pest is **not** used. PHPUnit is the skeleton default and avoids an extra framework.

**Frontend** (`pubspec.yaml`, all compatible with Dart 3.13 / Flutter 3.47):

| Package | Version | Purpose |
|---|---|---|
| `flutter_bloc` | `^9.1.2` | State management (required) |
| `bloc_concurrency` | `^0.3.1` | `restartable` and `droppable` event transformers |
| `get_it` | `^9.3.0` | DI (required) |
| `dio` | `^5.11.1` | HTTP (required) |
| `equatable` | `^3.0.0` | Value equality (required) |
| `go_router` | `^18.1.5` (requires Flutter ≥ 3.44) | Routing, web deep links, auth redirect |
| `flutter_secure_storage` | `^11.2.0` | Token storage on Android and iOS |
| `web` | `^1.1.2` | Read the XSRF cookie on web (conditional import) |
| `intl` | `^0.20.2` | Date display formatting only |
| dev: `bloc_test` `^10.0.1`, `mocktail` `^1.0.5`, `flutter_lints` `^6.0.0`, `flutter_test`, `integration_test` (SDK) | | Testing and lints |

Exact resolved versions are pinned by `composer.lock` and `pubspec.lock`, which are committed, during M1/M7.

### 1.2 Compatibility issues and the smallest fixes

| # | Issue | Impact | Smallest reasonable solution |
|---|---|---|---|
| T1 | **Xcode not installed** | iOS cannot be built, run or tested on this machine. Android and Web are unaffected. | **Accepted scope (C3):** iOS stays a target platform and its project and configuration are maintained, but local iOS build, simulator execution and verification are excluded from this assessment's verified acceptance criteria. iOS verification is pending an environment with Xcode installed. No iOS result will be claimed. |
| T2 | PHP 8.6 is days old, and the skeleton pins PHPUnit `^12.5.12` | PHPUnit 12.5 is not in Laravel's PHP 8.6 CI matrix | Resolved in the §1.3 decision record: PHPUnit `^13.4`, verified conflict-free by dependency resolution. Fallback to the skeleton constraint is also verified resolvable. No PHP downgrade. |
| T3 | MySQL 26.10 is newer than the versions Laravel documents | Small risk of grammar or edge-case differences | A smoke test in M1 (`migrate`, `migrate:rollback`, feature tests on MySQL). Laravel uses standard SQL for our schema (ENUM, FK, indexes). |
| T4 | MySQL system time zone is IST | `CURRENT_TIMESTAMP` defaults would be IST | Laravel sets the connection `timezone` to `+00:00`. The business date never comes from MySQL (`Clock` in PHP). |

### 1.3 Decision record: PHPUnit version (Phase 1 review item 8)

**Question:** are Laravel 13.44, PHP 8.6, PHPUnit 13.4 and the selected testing dependencies compatible, and should the skeleton's `phpunit/phpunit ^12.5.12` be overridden?

**Evidence gathered on 2026-12-01 (read-only; nothing installed into the project):**

1. **Declared constraints** (Packagist metadata, latest stable):

   | Package | Version | Constraint relevant to PHPUnit / PHP |
   |---|---|---|
   | `laravel/framework` | 13.44.1 | `php ^8.3`. No PHPUnit conflict. |
   | `nunomaduro/collision` | 8.9.6 | conflicts with `phpunit <11.5.50 \|\| >=14.0.0` → **13.4 allowed** |
   | `laravel/pao` | 1.1.6 | conflicts with `phpunit <12.5.23 \|\| >=13.0.0 <13.1.7 \|\| >=14.0.0` → **13.4 allowed** (13.0.0–13.1.6 excluded) |
   | `mockery/mockery` | 1.6.15 | `php >=7.3`, conflicts with `phpunit <8.0` → allowed |
   | `larastan/larastan` | 3.15.0 | `illuminate/support ^13`, `phpstan/phpstan ^2.3.5` (2.3.7) → allowed |
   | `phpunit/phpunit` | 13.4.8 | `php >=8.4.1` → PHP 8.6 allowed |
   | `phpunit/phpunit` | 12.5.45 | `php >=8.3` → PHP 8.6 allowed |

2. **Laravel's own CI** (`laravel/framework` 13.x `tests.yml`): PHP 8.3–8.5 are tested with PHPUnit 11.5, 12.5 and 13.0. **PHP 8.6 is tested only with PHPUnit 13.3** (`prefer-stable`).
3. **Composer dry-run resolution** in a scratch directory, using the skeleton's full `require`/`require-dev` plus Sanctum and Larastan:
   - with `phpunit ^12.5.12` → resolves (`phpunit 12.5.45`, `collision 8.9.6`, `pao 1.1.6`, `mockery 1.6.15`, `larastan 3.15.0`, `framework 13.44.1`)
   - with `phpunit ^13.4` → resolves (`phpunit 13.4.8`, same versions otherwise)
   - No conflicts in either case.

**Decision:** use **`phpunit/phpunit ^13.4`**. The only change to the skeleton's dev constraints is this one line. Reasons:
- It is the PHPUnit line that Laravel itself exercises on PHP 8.6.
- It is conflict-free with every skeleton dev dependency, including `laravel/pao`'s 13.0–13.1.6 exclusion.

All other skeleton constraints are kept as shipped.

**Not yet proven (verified in M1, not assumed):**
- Runtime behaviour on PHP 8.6, such as deprecation output from PHPUnit, Mockery or Collision. This needs installation and an actual test run.

**Fallback:** if M1's test run shows a PHPUnit-13-specific failure, revert to the skeleton's `^12.5.12` (verified resolvable above), record the exact error in `AI_DEVELOPMENT_LOG.md`, and update this record.

**Flutter test stack:** a `flutter pub get --dry-run` in a scratch directory with the planned `pubspec.yaml` resolved without conflicts against Flutter 3.47.9 / Dart 3.13.7: `bloc_test 10.0.1`, `mocktail 1.0.5`, `bloc 9.2.2`, `flutter_bloc 9.1.2`, `flutter_lints 6.0.0` (`lints 6.1.0`), plus the runtime packages in §1.1. Pub reported 7 transitive packages held below their latest versions by SDK pins. This is normal and not a conflict.


### 1.4 Effective minimum PHP version (PR #1 review, finding M3)

`laravel/framework` 13.x declares `php ^8.3`, but the dependency set actually locked in `backend/composer.lock` needs more:
- **Runtime:** Laravel 13 resolves to the **Symfony 8.2** components (`symfony/http-kernel`, `http-foundation`, `console`, `error-handler`, `finder`, `mailer`, `clock`, …). These declare `php >=8.4.1`.
- **Development:** PHPUnit 13.4 declares `php >=8.4.1`.

`composer install` from the lock file therefore fails on PHP 8.3 and on 8.4.0. `backend/composer.json` declares **`"php": "^8.4.1"`** (≥ 8.4.1, < 9) so the requirement is explicit and Composer reports it clearly. Only the lock's `content-hash` and `platform.php` fields changed; no package version changed (`composer update --lock`: "Nothing to modify in lock file").

## 2. Backend environment

`backend/.env.example` (committed; `.env` is git-ignored). Values shown are development defaults.

```dotenv
APP_NAME="Zylu EMS"
APP_ENV=local
APP_DEBUG=true
APP_URL=http://localhost:8000
APP_TIMEZONE=UTC                  # storage/serialisation timezone
BUSINESS_TIMEZONE=Asia/Kolkata    # defines "today" for the highlighting rule (A1)

DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=zylu_ems
DB_USERNAME=zylu
DB_PASSWORD=
DB_TIMEZONE=+00:00

SESSION_DRIVER=database
SESSION_LIFETIME=120
SESSION_DOMAIN=                   # empty = host-only cookie in dev; .example.com in production (SECURITY_DESIGN §2.3)
SESSION_SECURE_COOKIE=false       # true in production
SESSION_SAME_SITE=lax
CACHE_STORE=database
QUEUE_CONNECTION=sync

SANCTUM_STATEFUL_DOMAINS=localhost:8080
AUTH_TOKEN_TTL_MINUTES=10080     # per-token expires_at (sanctum.expiration stays null); SECURITY_DESIGN §2.1
CORS_ALLOWED_ORIGINS=http://localhost:8080

SEED_ADMIN_NAME="HR Admin"
SEED_ADMIN_EMAIL=                  # no default (M3 decision D1); set locally
SEED_ADMIN_PASSWORD=               # set locally; never commit
```

`backend/.env.testing` uses `DB_DATABASE=zylu_ems_testing` and `BCRYPT_ROUNDS=4`. It contains no secrets and is committed.

**Database setup gate (C7):** the databases `zylu_ems` and `zylu_ems_testing` and the `zylu` user **do not exist yet**. They are not created during specification. M1 will present the exact SQL and **request explicit approval** before running anything against MySQL. No MySQL configuration is changed at any point.

Development server:
```bash
php artisan serve --host=127.0.0.1 --port=8000   # emulator / simulator / web
php artisan serve --host=0.0.0.0 --port=8000     # only when testing on a physical device on the LAN
```

## 3. Flutter environment

### 3.1 Strategy: `--dart-define-from-file`

`AppConfig` reads compile-time constants:

| Key | Example | Required |
|---|---|---|
| `APP_ENV` | `dev` \| `prod` | yes |
| `API_BASE_URL` | `http://10.0.2.2:8000/api/v1` | yes. The app fails fast at startup if empty. Release builds also require `https://`. |

Files in `frontend/config/`:

| File | Committed | `API_BASE_URL` |
|---|---|---|
| `dev.android.json` | yes | `http://10.0.2.2:8000/api/v1` (emulator alias for the host loopback) |
| `dev.ios.json` | yes | `http://127.0.0.1:8000/api/v1` (simulator shares the host network) |
| `dev.web.json` | yes | `http://localhost:8000/api/v1` (must be `localhost`, not `127.0.0.1`, so it is the same site as the app origin) |
| `dev.android-device.json` | yes | `http://127.0.0.1:8000/api/v1` (physical Android device via `adb reverse tcp:8000 tcp:8000`) |
| `prod.example.json` | yes (template) | `https://api.example.com/api/v1` |
| `*.local.json` | **no** (git-ignored) | Physical devices: the developer's LAN IP lives only here |

Only loopback aliases are committed. **No developer machine IP addresses appear in code or committed config.**

Run commands:
```bash
flutter run -d emulator-5554 --dart-define-from-file=config/dev.android.json
flutter run -d "iPhone 16"   --dart-define-from-file=config/dev.ios.json      # requires Xcode; not verified in this assessment (T1)
flutter run -d chrome --web-port=8080 --dart-define-from-file=config/dev.web.json
flutter build web --release  --dart-define-from-file=config/prod.json
```

### 3.2 Android

- `android/app/src/main/AndroidManifest.xml`: `INTERNET` permission (needed by release builds).
- `android/app/src/debug/res/xml/network_security_config.xml` permits cleartext only for `10.0.2.2`, `localhost` and `127.0.0.1`. It is referenced from the **debug** manifest only. Release stays HTTPS-only.
- `flutter_secure_storage` needs `minSdkVersion` ≥ 23 (set in `build.gradle`).
- Physical device (recommended): `adb reverse tcp:8000 tcp:8000`, then run with `config/dev.android-device.json`. No IP address is needed. Alternative: run Laravel with `--host=0.0.0.0` and put the LAN IP in a git-ignored `config/dev.device.local.json`.

### 3.3 iOS

- `ios/Runner/Info.plist`: `NSAppTransportSecurity → NSAllowsLocalNetworking = YES` (local HTTP for development only; production uses HTTPS).
- Keychain access via `flutter_secure_storage` with no extra entitlements for simulator builds.
- Minimum iOS deployment target follows the Flutter 3.47 template default.
- **Verification status: pending an environment with Xcode installed (T1, C3).** The iOS run command and settings above are documented for that environment and have **not** been executed in this assessment.

### 3.4 Web

- Run on a **fixed port** (`--web-port=8080`) so the CORS and Sanctum stateful-domain configuration is stable.
- Dio uses `BrowserHttpClientAdapter(withCredentials: true)` through a conditional import (`http_adapter_web.dart` vs `http_adapter_io.dart`).
- In development, `localhost:8080` (app) and `localhost:8000` (API) are the **same site**, so the session and XSRF cookies work with `SameSite=Lax`. Always open the app at `http://localhost:8080`. Mixing `127.0.0.1` and `localhost` breaks cookie delivery.
- The complete cookie, CORS, CSRF and stateful-domain checklist is in [SECURITY_DESIGN.md §2.3](SECURITY_DESIGN.md#23-web-configuration-checklist-cookies-cors-csrf-stateful-domains).
- go_router uses path URL strategy (`usePathUrlStrategy()`). The production web server must rewrite unknown paths to `index.html`.

## 4. CORS summary

| Environment | Allowed origin(s) | Stateful domains | Credentials |
|---|---|---|---|
| Local | `http://localhost:8080` | `localhost:8080` | yes |
| Production | `https://app.example.com` | `app.example.com` | yes |

Mobile clients do not need CORS.

## 5. Development vs production

| Concern | Development | Production |
|---|---|---|
| `APP_DEBUG` | true | **false** |
| Transport | HTTP on loopback | **HTTPS only** + HSTS |
| Session cookie | not Secure, `SESSION_DOMAIN` empty (host-only `localhost` cookie) | `Secure`, `SESSION_DOMAIN=.example.com` |
| CORS origins | localhost:8080 | exact production origin |
| Flutter config | `dev.*.json` | `prod.json` (generated in CI from secrets/vars; not committed) |
| Seeds | Full demo + boundary data | Admin only, from env (or none) |
| Logging | Dio logs (redacted), Laravel `debug` | No client logs. Laravel `warning`+ |
| Scheduler | manual | `sanctum:prune-expired` daily |
