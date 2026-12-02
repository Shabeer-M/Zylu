# Testing Strategy

| | |
|---|---|
| Status | Draft. Updated for Phase 1 review clarifications C3, C5, C6, C8, technical review TR1–TR6, and PR #1 review findings M1/M2 (2026-12-01). Implemented through M11; no formal final approval is recorded, so it stays Draft pending human review (2026-12-02). |
| Principle | Tests are reported as passing **only** after they have actually been executed. Every run used to close a milestone is recorded in `AI_DEVELOPMENT_LOG.md` with the command and summary output. |

## 1. Approach

```text
            ┌──────────────┐  integration_test (Flutter ↔ real local API), few
            │   E2E        │
          ┌─┴──────────────┴─┐  Laravel feature tests (HTTP + MySQL), widget tests
          │  Integration     │
        ┌─┴──────────────────┴─┐  Domain/use case/BLoC/repository unit tests, many and fast
        │        Unit           │
        └───────────────────────┘
```

- **Test-first for business rules.** `CalendarDate` and `LongServiceHighlightPolicy` tests are written before the implementation (M2).
- **Deterministic time.** The backend binds `FixedClock` in tests and never calls `now()` for business logic. Flutter tests use fixed JSON fixtures. Flutter has no date logic for the rule.
- **Real database for integration.** Laravel feature and repository tests use MySQL (`zylu_ems_testing`), not SQLite.
- **No network in unit tests.** Flutter data sources are tested with a mocked `Dio`/`HttpClientAdapter`. Repositories are tested with mocked data sources.

## 2. Tools

| Side | Tools |
|---|---|
| Laravel | PHPUnit `^13.4` (decision and fallback in [PLATFORM_CONFIGURATION.md §1.3](PLATFORM_CONFIGURATION.md#13-decision-record-phpunit-version-phase-1-review-item-8)), Laravel testing helpers (`RefreshDatabase`, `actingAs` / `Sanctum::actingAs`, `assertJson*`), Mockery, Larastan (static), Pint (style) |
| Flutter | `flutter_test`, `bloc_test`, `mocktail`, `integration_test`, `flutter analyze` |

## 3. Architecture guard tests

| Side | Test | Fails when |
|---|---|---|
| Laravel | `tests/Architecture/DomainIsFrameworkFreeTest` | Any file in `app/Domain` references `Illuminate\`, `Laravel\`, `Carbon\`, `Symfony\`, `App\Infrastructure\`, `App\Http\` or `App\Application\`, **or any of Laravel's global facade aliases** (`DB`, `Cache`, `Log`, `Date`, `Eloquent`, …, read from `Facade::defaultAliases()`). These are caught whether imported (`use DB;`) or written fully qualified (`\DB::table()`). |
| Laravel | `tests/Architecture/ApplicationLayerTest` | `app/Application` imports `Illuminate\Database`, `Illuminate\Http`, `App\Infrastructure\` or `App\Http\`, or calls `now(` / `Carbon::now` |
| Laravel | `tests/Architecture/ControllersAreThinTest` | A controller imports an Eloquent model or `DB` |
| Flutter | `test/architecture/domain_purity_test.dart` | Any `lib/features/*/domain/**` or `lib/core/error/**` file imports `package:flutter/`, `package:dio/`, `package:flutter_secure_storage/` or a `data/` or `presentation/` path |
| Flutter | `test/architecture/presentation_boundary_test.dart` | Presentation imports `data/` or `package:dio/` |
| Flutter | `test/architecture/no_browser_token_storage_test.dart` | `pubspec.yaml` depends on `shared_preferences`, or any file under `features/auth/` references `localStorage`, `sessionStorage` or `indexedDB` (SECURITY_DESIGN §2.4) |
| Laravel | `tests/Architecture/BusinessDateSourceTest` | Domain, Application or Http reads the current time. **Always flagged:** `now()`, `today()`, `date()`, `time()`, `microtime()`, `hrtime()`, `gmdate()`, `idate()`, `getdate()`, `localtime()`, `gettimeofday()`, `mktime()`, `gmmktime()`, and Carbon `now`/`today`/`tomorrow`/`yesterday`/`createFromTime`/`createFromDate`/`createMidnightDate`. **Flagged unless the first argument is an absolute date literal:** `new DateTime[Immutable]` (with or without parentheses), `strtotime()`, `date_create[_immutable]()`, Carbon `parse()`/`make()`, and Carbon `create()` with no arguments. **`createFromFormat()` is flagged** unless the format resets fields with `!` or `\|`. **SQL in strings:** `CURDATE()`, `NOW()`, `CURRENT_DATE`, `CURRENT_TIMESTAMP`, `SYSDATE()`, `UTC_DATE()`, … are flagged. **Also:** only `App\Application\Shared\BusinessDate` may depend on `Clock` in Domain, Application and Http. Infrastructure (`SystemClock`, `DomainServiceProvider`) is exempt (ADR-002 §3, §9; active since M2). |
| Flutter | `test/architecture/no_highlight_logic_test.dart` | Employees feature code contains `difference(`, `DateTime.now()` or `inDays` outside display formatting utilities (AC-42) |

These are plain file-scanning tests: cheap, readable, with no extra dependencies.

**Mandatory layers (PR #1 review finding L4, fixed in M2):** `app/Domain`, `app/Application`, `app/Infrastructure` and `app/Http` must exist and contain PHP files. A missing or empty layer makes the guard **fail**; it is never skipped. `LayerPresenceTest` proves that `requireLayer()` raises a real failure, not a skip, for a missing directory. During M2, moving `app/Domain` away turned the architecture suite red: 4 failures, 0 skipped. `SourceScanner` uses PHP's tokenizer, so comments never cause false positives.
- `SourceScannerTest` proves detection against fixtures with one annotated violation per line (`Fixtures/TimeReadViolations.php`, `ViolatingClass.php`, `FullyQualifiedAliasClass.php`).
- It also proves the absence of false positives against legitimate code (`TimeReadAllowed.php`, `CleanClass.php`): absolute ISO dates, `@timestamp`, `createFromFormat('!Y-m-d', …)`, `Carbon::create(2020, 2, 29, …)`, methods named `now`/`date`, and prose such as "call now() later".

**Limitations of static scanning:**
- A date string held in a variable can't be classified, so `new DateTimeImmutable($input)` is allowed. It's the normal way to parse given input.
- Indirect calls (callables, `call_user_func`, reflection, variable functions) and clock reads inside third-party code are invisible.
- SQL is recognised only inside PHP string literals. Lowercase `now()` counts only when the string also contains SQL keywords.

The guards are a safety net. The `Clock`/`BusinessDate` design (ADR-002 §3) is the primary control.

**Database safety for tests (PR #1 review, finding M1):**
- `phpunit.xml` forces `DB_CONNECTION=mysql` and `DB_DATABASE=zylu_ems_testing` through both `<env force="true">` and `<server force="true">`. `<env>` alone is not enough, because Laravel reads `$_SERVER` first.
- `Tests\TestCase::setUpTraits()` runs `TestingDatabaseGuard` before any database trait. It refuses to run unless the connection is MySQL, the database is exactly `zylu_ems_testing`, and configuration is not cached.
- `TestingDatabaseIsolationTest` proves this with PHPUnit subprocesses:
  - exported `DB_DATABASE=zylu_ems` cannot redirect the suite;
  - a `RefreshDatabase` probe with an unsafe database aborts before migrating.
- Tests that connect to the database skip with an explicit reason when `DB_PASSWORD` is not exported.

## 4. Highlighting boundary matrix

Every row is a **policy unit test** (pure PHP). Rows marked ★ are also an **API feature test** asserting `is_highlighted` and `years_of_service` in JSON, and are included in the `highlighted=true` filter test.

Coverage by calendar case (C5):
- **Non-leap anniversary:** rows 1–7 and 14 (today in 2026, a non-leap year).
- **29 February joiner, anniversary in a non-leap year → 28 February:** rows 8, 9, 10, 13.
- **Today is 29 February (leap year):** rows 11, 12.
- **29 February joiner, anniversary in a leap year:** row 15.

| # | Joining date | Today (FixedClock) | Status | Expected `is_highlighted` | Expected `years_of_service` | Case |
|---|---|---|---|---|---|---|
| 1 ★ | 2020-12-01 | 2026-12-01 | active | true | 6 | Six years |
| 2 ★ | 2021-12-01 | 2026-12-01 | active | **false** | 5 | Exactly five years |
| 3 ★ | 2021-11-30 | 2026-12-01 | active | **true** | 5 | Five years + 1 day |
| 4 | 2021-12-02 | 2026-12-01 | active | false | 4 | Five years − 1 day |
| 5 ★ | 2022-12-01 | 2026-12-01 | active | false | 4 | Four years |
| 6 ★ | 2018-12-01 | 2026-12-01 | inactive | false | 8 | Inactive, 8 years |
| 7 ★ | 2024-12-01 | 2026-12-01 | inactive | false | 2 | Inactive, 2 years |
| 8 ★ | 2020-02-29 | 2025-02-28 | active | **false** | 5 | Leap joiner, anniversary day (28 Feb) |
| 9 ★ | 2020-02-29 | 2025-03-01 | active | **true** | 5 | Leap joiner, day after anniversary |
| 10 | 2020-02-29 | 2025-02-27 | active | false | 4 | Leap joiner, day before anniversary |
| 11 | 2019-02-28 | 2024-02-29 | active | true | 5 | Today is 29 Feb (cutoff rolls to 1 Mar) |
| 12 | 2019-03-01 | 2024-02-29 | active | false | 4 | Today is 29 Feb, not yet |
| 13 | 2024-02-29 | 2029-02-28 | active | false | 5 | Leap joiner, next cycle |
| 14 | 2026-12-01 | 2026-12-01 | active | false | 0 | Joined today |
| 15 | 2016-02-29 | 2024-02-29 | active | true | 8 | Leap joiner on a leap year |

Additional rule tests:

- **Cutoff equivalence, pure (exhaustive):** for every `today` from 2022-01-01 to 2030-12-31 and every `joining` from 2014-01-01 to `today`, assert `isHighlighted(active, j, t) === j < qualifyingJoinedBefore(t)`. During Phase 1 a throwaway Python prototype of exactly this check ran over **15,008,442 pairs with 0 mismatches**. The naive "clamp to 28 Feb" cutoff produced 2 mismatches, which is why the rolling cutoff exists. The PHP test may sample to keep runtime under 2 s, but it must include every 28 Feb, 29 Feb and 1 Mar in the range.
- **Cutoff equivalence, database (MySQL):** see §5.3. This proves the actual SQL predicate matches the policy for active and inactive rows.
- **Business timezone (`SystemClock`):** an instant of `2026-11-30T19:00:00Z` with `Asia/Kolkata` gives today `2026-12-01`. With `UTC` it gives `2026-11-30`. An instant of `2026-11-30T18:29:59Z` gives `2026-11-30` (just before midnight IST).
- **One business date per request (feature test, TR1):** bind a `SequenceClock` that returns `2026-11-30` on its first call and `2026-12-01` on any later call (simulating a request that crosses midnight).
  - `POST /employees` with `joining_date = 2026-11-30` passes validation.
  - In the same request, the created resource's `meta.as_of = 2026-11-30` and `years_of_service`/`is_highlighted` are computed for 2026-11-30.
  - `GET /employees?highlighted=true` in another request: every item's `is_highlighted`, the filter results and `meta.as_of` agree.
  - The clock is called **exactly once per request**.
- **Scope reset (feature test):** two consecutive requests against a `SequenceClock` get different dates. This proves `BusinessDate` is not a process-wide singleton.
- **Timezone end-to-end (feature test):** with `SystemClock` and the instant frozen at `2026-11-30T20:00:00Z` (01:30 IST on 2026-12-01), `meta.as_of = 2026-12-01`. A joiner of 2021-11-30 is highlighted in both the item and the `highlighted=true` results, and a joiner of 2021-12-01 is excluded from both (AC-09).
- **Validation uses the business date (feature test):** at the same frozen instant, `joining_date = 2026-12-01` passes and `2026-12-02` fails with 422 (AC-08). This test would fail if `before_or_equal:today` (UTC) were used.
- **No 365-day arithmetic:** covered implicitly by rows 8–15, which fail under a 365-day approximation.

## 5. Laravel test plan

### 5.1 Domain unit tests (`tests/Unit/Domain`)
- `CalendarDateTest` (TR2, explicit arithmetic):
  - Strict parsing rejects `2023-02-29`, `2026-13-01`, `2026-1-1`, `2026-02-30` and the empty string.
  - `isLeapYear`: 2024 ✓, 2025 ✗, 2000 ✓, 1900 ✗, 2100 ✗.
  - `addYearsClamped`: `2020-02-29 + 5 = 2025-02-28`; `2020-02-29 + 4 = 2024-02-29`; `2020-02-29 + 80 = 2100-02-28` (century non-leap); `2021-11-30 + 5 = 2026-11-30`; `2019-03-01 + 5 = 2024-03-01`.
  - `subYearsRolling`: `2024-02-29 − 5 = 2019-03-01`; `2028-02-29 − 4 = 2024-02-29`; `2026-12-01 − 5 = 2021-12-01`; `2025-02-28 − 5 = 2020-02-28`.
  - Comparisons, equality and immutability.
  - A static guard test asserts that `CalendarDate.php` does not call `modify(`, `add(`, `sub(`, `DateInterval` or Carbon, so it never relies on implicit overflow.
- `LongServiceHighlightPolicyTest`: matrix rows 1–15, with **exactly 5 years** and **5 years + 1 day** asserted explicitly for both a normal date and a 29 Feb joiner; inactive variants of every row (always false); pure cutoff equivalence; `completedYears` for joining = today; a domain guard for joining after today.
- `BusinessDateTest` (Application): with a `SequenceClock`, `today()` returns the first date on every call and the clock is invoked once. A new instance reads the clock again.
- `EmployeeTest`: invariants (valid status enum, non-empty names, valid email shape as defence in depth).
- `EmploymentStatusTest`: `from('active')`, rejection of unknown values.

### 5.2 Application / use case tests (`tests/Unit/Application`)
Use cases are tested with **in-memory fake repositories** and `FixedClock`.
- `ListEmployees`: translates `highlighted=true/false` to the correct cutoff filter. Attaches `isHighlighted`, `yearsOfService` and `asOf`.
- `CreateEmployee`: unknown department → `DepartmentNotFound`. Duplicate email or code → `DuplicateEmployee`.
- `UpdateEmployee`: not found → `EmployeeNotFound`. Uniqueness ignores self.
- `DeleteEmployee`: not found → exception. Success removes the record from the fake.
- `DeleteDepartment`: with employees → `DepartmentHasEmployees`. Empty → deleted.
- `Login`: token mode vs session mode against a fake `Authenticator`.

### 5.3 Repository / database tests (`tests/Feature/Persistence`, MySQL)

> **Implemented in M3** (`tests/Feature/Persistence`, `tests/Feature/Database`): `EloquentEmployeeRepositoryTest`, `EloquentDepartmentRepositoryTest`, `HighlightedFilterEquivalenceTest`, `PersistenceSchemaTest`, `PersistenceMigrationRoundTripTest`, `PersistenceFactoryTest`, `SeederTest`. Every sort is asserted at SQL level to end with the `id` tie-breaker, because a result-only check passed by luck when the tie-breaker was removed. **Credentials (M3 decision D5):** tests using `RefreshDatabase` and the other database traits are skipped with a reason when `DB_PASSWORD` is not exported. `TestingDatabaseGuard` still runs first and refuses unsafe configurations.
- `EloquentEmployeeRepository`: paginate with each filter and combinations. Sort whitelist mapping. Stable ordering via the `id` tiebreaker. Mapper round-trip entity ↔ model. Department eager loaded (assert query count, no N+1).
- **Search (TR5, AC-25):** matches on first name, last name, combined `"Ananya Rao"` and partial `"nya R"`, email and employee code. Case-insensitive (`"RAO"`) and accent-insensitive (`"jose"` ↔ `"José"`). Whitespace normalisation (`"  Ananya   Rao "`). Literal wildcards: `"%"`, `"_"` and `"!"` return only rows that contain those literal characters (fixtures include one employee whose code contains `_`). Reverse order `"Rao Ananya"` does not match (documented).
- **Highlighted filter, database equivalence (TR2, AC-09a):**
  - Seed one active and one inactive employee for every joining date 2018-01-01 → 2025-12-31, plus specific 2095–2096 joiners for century dates.
  - For each `today` in {every day 20 Feb–5 Mar of 2023, 2024, 2025 and 2028; the exact-5-years and 5-years+1-day dates of a mid-year joiner; 2100-02-28; 2100-03-01}, run the real repository with `highlighted=true` and with `highlighted=false`, using the cutoff from the policy.
  - Assert the id sets equal the policy's true-set and false-set computed in PHP, that they are disjoint, and that their union is all rows.
  - Runs in a single transaction. The target runtime is under 10 s.

### 5.4 Database constraint tests (`tests/Feature/Database`)
- Unique `employee_code`, unique `email` (including case variants), unique `departments.name`.
- FK: inserting an employee with an unknown `department_id` fails. Deleting a department with employees fails at the **DB level** (bypassing the use case).
- ENUM rejects `status='retired'`. NOT NULL columns reject nulls.
- No derived columns: assert `Schema::hasColumn('employees', 'years_of_service' | 'is_highlighted' | 'experience')` is false.
- Migration round-trip: `migrate:fresh` → `migrate:rollback` (all) → `migrate` succeeds.

### 5.5 API feature tests (`tests/Feature/Api/V1`)
- **Auth**: login success (token mode) returns the token shape. Wrong password and unknown email both return `401 INVALID_CREDENTIALS` with identical bodies. Missing `device_name` in token mode returns 422. `me` with a token returns 200.
- **Failed-login limit (M4 decisions C and C1):**
  - after 5 failures, the next attempt returns 429 with `Retry-After`, even with the correct password, and no hash is checked;
  - unknown emails count;
  - successes never count and clear the counter;
  - case variants of the email share one limit;
  - another IP or email is separate;
  - `Retry-After` counts down and the window expires;
  - 422s don't count.
- **Decision B:** a bearer token on a stateful request (login, `me`, logout) returns 401. Mobile bearer requests are unaffected.
- **Token lifecycle (TR4, AC-12, AC-19)**, with `freezeTime()`/`travel()` and `forgetGuards()` between requests:
  - `expires_at` in the response equals the DB value and equals login + `AUTH_TOKEN_TTL_MINUTES`.
  - Token valid at TTL − 1 min. `401 UNAUTHENTICATED` at TTL + 1 min.
  - A manually expired row returns 401.
  - Re-login with the same `device_name` deletes the previous token.
  - Logout deletes only the current token: a second token of the same user still works, and the logged-out token returns 401.
  - `sanctum:prune-expired --hours=24` removes only tokens expired more than 24 h ago.
- **Session lifecycle:** stateful login via `/sanctum/csrf-cookie` regenerates the session ID. A request without `X-XSRF-TOKEN` returns 419. Logout invalidates the session: the old session cookie returns 401 and the CSRF token changes.
- **No registration**: `POST /api/v1/auth/register` returns 404 (AC-15).
- **Mode selection (C6, AC-16):** a stateful-origin login response has no `token` key **even when `device_name` is sent**, and the `personal_access_tokens` count is unchanged. A login without `device_name` from a non-stateful request returns 422 and creates no token. CORS preflight from a non-allow-listed origin gets no `Access-Control-Allow-Origin`. CORS from the allow-listed origin includes `Access-Control-Allow-Credentials: true`. These tests verify the intended flows. They are not presented as proof that non-official clients cannot obtain tokens (SECURITY_DESIGN §2.4).
- **Unauthorized access**: every employee and department endpoint without credentials returns 401 with `code=UNAUTHENTICATED` (data-provider over all routes).
- **Employees**: list envelope and pagination meta. `per_page` bounds. Each filter and combinations. Invalid `sort` returns 422. Empty result gives 200 with `data: []` and `total: 0`. Show 200 and 404. Create 201 with `Location`. Update 200. Delete 204 then show 404, and `assertDatabaseMissing` (**hard delete**). Boundary rows ★ through the API with `FixedClock`.
- **Validation**: each field rule (required, format, max length, regex, `exists`, `unique`, future `joining_date`, invalid status) returns 422 with the error under the correct key.
- **Departments**: CRUD. `employees_count`. Duplicate name returns 422. Delete in use returns 409 `DEPARTMENT_HAS_EMPLOYEES` and the department still exists.
- **Error envelope**: 404 for an unknown route, 405, and 500 (forced exception) all match the documented shape. No trace when debug is off.

## 6. Flutter test plan

### 6.1 Entity and model tests
- `Employee` equality (Equatable). `EmployeeModel.fromJson` maps every field, including nullable `phone` and nested department. `joining_date` parses as a **date-only UTC** `DateTime`, so there is no off-by-one in negative-UTC-offset timezones. Unknown JSON fields are ignored. Malformed JSON → `ServerException`.
- `EmployeeDraftModel.toJson` produces the API field names and `YYYY-MM-DD`.

### 6.2 Use case tests
- Each use case delegates to the repository with the correct parameters and passes through `Result`.

### 6.3 Repository tests
- Success maps models to entities. Each `AppException` maps to the right `Failure` (network, 401, 404, 409, 422 with field errors, 429, 5xx). The auth repository saves and clears the token through `SessionStore` (mobile variant) and does nothing for the browser variant.
- **Web auth repository (AC-17):** a login response that contains a `token` returns `ConfigurationFailure`, the token is not passed to any store, and the user is not authenticated. The web data source never sends `device_name`.
- **Mobile auth repository:** the login request always includes `device_name`. The token is written only via `SecureSessionStore` (mocked `FlutterSecureStorage`).

### 6.4 Data source and API error-handling tests
- Mocked `HttpClientAdapter` returns canned responses. Verify paths, query parameters (`highlighted`, `department_id`, `sort`, `page`), headers (`Authorization` added by `AuthInterceptor`, `X-XSRF-TOKEN` on web), and that `ApiErrorMapper` parses the error envelope (`code`, `errors`).
- **Department fetch-all (TR6, AC-48):**
  - 1 page: a single request.
  - 150 departments over 2 pages of 100: requests `page=1` then `page=2` with `per_page=100&sort=name`, and returns 150 unique items in order.
  - A duplicate id across pages is de-duplicated.
  - A failure on page 2 returns a failure, not a partial list.
  - `last_page = 21` → `DepartmentListTooLargeFailure` after the 20-page cap, with no truncated success.
- `UnauthorizedInterceptor`: a 401 on a protected route notifies `SessionExpiryNotifier`. A 401 on `/auth/login` does not.

### 6.5 BLoC tests (`bloc_test`)
- `AuthBloc`: restore session → authenticated or unauthenticated. Logout. Session expiry event → unauthenticated with a reason.
- `LoginBloc`: submitting → loading → success. Invalid credentials failure. Rate-limited failure.
- `EmployeeListBloc`: initial load success, **empty**, failure then retry. **Pagination**: next page appends, end reached ignores further requests (`droppable`), load-more failure keeps items and exposes `loadMoreFailure`. Search debounced (350 ms with `fakeAsync`) and resets to page 1. Filter change resets to page 1 and cancels in-flight (`restartable`). Refresh.
- `EmployeeFormBloc`: create and edit success. 422 maps to field errors. Department options are loaded.
- `DepartmentOptionsBloc`: loads the complete list once. Exposes loading, success and failure with retry. Shared by the list filter and the form (no second request).
- `EmployeeDetailBloc`: load, not found, delete success, delete failure.

### 6.6 Widget tests
- `EmployeeCard` / table row: highlighted → green treatment **and** the "More than 5 years" badge with its semantics label. Not highlighted → neither. Inactive → "Inactive" chip (AC-40, AC-41).
- `EmployeeListPage` for each state: loading, success, empty (with and without filters), error with retry, load-more footer.
- `LoginPage`: validation messages, submit disabled while loading, error display.
- `EmployeeFormPage`: required-field validation, date picker cannot choose future dates, server field errors displayed.
- Delete confirmation dialog: cancel does nothing, confirm dispatches delete.
- **Responsive**: render the list page at 390×844, 800×1024 and 1440×900. Assert the layout variant and no overflow exceptions (AC-46).

### 6.7 Integration tests (`integration_test/`)
Run against a locally seeded API (`php artisan migrate:fresh --seed` on a test schema):
- Login → list shows seeded boundary employees, with the highlighted ones marked.
- Search and highlighted filter → create → edit → delete (confirm) → logout.
- Executed on **Chrome (web)** and the **Android emulator**.
- **Chrome only:** after login, assert through `package:web` that `window.localStorage` and `window.sessionStorage` contain no auth data, and that `document.cookie` does not expose the session cookie (it is HttpOnly). Only `XSRF-TOKEN` is visible (AC-14).
- **iOS is out of local verification scope** (C3, REQUIREMENTS §7.1). No iOS integration run will be attempted or reported as passed. The shared Dart code is still covered by host-run unit, BLoC and widget tests.

## 7. Commands and gates

| Gate | Command | Required for |
|---|---|---|
| Backend style | `vendor/bin/pint --test` | Every PR |
| Backend static | `vendor/bin/phpstan analyse` (Larastan, level 6) | Every PR |
| Backend tests | `php artisan test` (MySQL testing DB) | Every PR |
| Flutter analyze | `flutter analyze` (0 issues) | Every PR |
| Flutter tests | `flutter test` | Every PR |
| Flutter integration | `flutter test integration_test -d chrome` / `-d emulator-5554` | M11 |

Coverage targets (guidance, not a goal in itself): Domain and Application **100%** of lines for the highlight rule and use cases. Overall backend ≥ 85%. Flutter domain, data and BLoCs ≥ 85%.

## 8. Reporting

Each milestone PR description and the `AI_DEVELOPMENT_LOG.md` entry include:

- The exact commands run.
- Pass, fail and skip counts as printed by the tool.
- Any failure, its cause and the fix (or its status if still open).
- What was **not** run, and why. iOS is always listed as "not verified: pending an environment with Xcode (C3)".
