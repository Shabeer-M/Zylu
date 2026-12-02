# Requirements Specification

| | |
|---|---|
| Status | Draft. Updated for Phase 1 review clarifications C1–C8 and technical review TR1–TR6 (2026-12-01). Implemented through M11 and the UI redesign on the local branch chain; no formal final approval is recorded in this repository, so the status stays Draft pending human review (2026-12-02). |
| Last updated | 2026-12-01 |
| Source | Phase 0 alignment + Phase 1 brief (approved decisions) |

Identifiers: **BR** business rule, **FR** functional (backend API), **FF** functional (Flutter), **NFR** non-functional, **A** assumption, **AC** acceptance criterion.

## 1. Approved decisions (binding)

These decisions are final and must not change without explicit human approval.

| # | Requirement | Approved decision |
|---|---|---|
| D1 | Experience calculation | Strictly more than five calendar years |
| D2 | February 29 anniversary | February 28 in non-leap years |
| D3 | Department | Separate `departments` table |
| D4 | Employee deletion | Hard delete |
| D5 | Flutter functionality | Full CRUD (employees) |
| D6 | Search | Supported |
| D7 | Filters | Supported |
| D8 | Pagination | Supported |
| D9 | Authentication | Laravel Sanctum |
| D10 | Platforms | Android, iOS, Web |
| D11 | Git workflow | Feature branches and milestone PRs |
| D12 | Engineering approach | Strict but pragmatic Clean Architecture |

## 2. Business rules

| ID | Rule |
|---|---|
| BR-1 | An employee is **highlighted** if and only if `status = active` AND `today > anniversary(joining_date, 5)`. |
| BR-2 | `anniversary(d, n)` is the same month and day as `d`, `n` years later. When `d` is 29 February and the target year is not a leap year, the anniversary is 28 February. |
| BR-3 | "Exactly five years" (today equals the fifth anniversary) does **not** qualify. "Five years and one day" qualifies. |
| BR-4 | `years_of_service` = the number of anniversaries (using BR-2) that are on or before today, i.e. completed whole calendar years. It is 0 when `joining_date = today`. |
| BR-5 | `today` is the current calendar date in the **business timezone** `Asia/Kolkata` (`BUSINESS_TIMEZONE`, A1/C5). It is read from the `Clock` **once per request** through the request-scoped `BusinessDate`, and that single value is used for `is_highlighted`, `years_of_service`, the `highlighted` list filter, `joining_date` validation (BR-10) and `meta.as_of`, even if the request crosses midnight. Boundary seed data uses one date per seeding run (ADR-002 §3). |
| BR-6 | Joining dates are date-only values with no time and no timezone. |
| BR-7 | `is_highlighted` and `years_of_service` are derived at request time. They are never stored. |
| BR-8 | The backend is the only component that evaluates BR-1..BR-4. Flutter renders `is_highlighted` and `years_of_service` exactly as received. |
| BR-9 | Calculations are calendar-based. Dividing day counts by 365 or 365.25 is forbidden. |
| BR-10 | `joining_date` must not be in the future relative to `today` (BR-5). |
| BR-11 | A department that still has employees cannot be deleted. |
| BR-12 | Employee deletion is permanent (hard delete). |
| BR-13 | Year arithmetic on dates is explicit: anniversaries clamp 29 Feb → 28 Feb in non-leap years. The highlighted-filter cutoff rolls 29 Feb → 1 Mar when subtracting into a non-leap year. Neither relies on implicit PHP or Carbon overflow (ADR-002 §1). |

> Note on BR-1 vs BR-4: an employee at 5 years and 1 day has `years_of_service = 5` **and** `is_highlighted = true`. The highlight is not `years_of_service > 5`. Clients must use `is_highlighted`. See ADR-002.

## 3. Functional requirements — Backend API

| ID | Requirement |
|---|---|
| FR-01 | `POST /api/v1/auth/login` authenticates by email and password. Mobile clients receive a Sanctum personal access token. Web (first-party SPA) clients receive a session cookie. |
| FR-02 | `POST /api/v1/auth/logout` revokes the current token (mobile) or invalidates the session (web). |
| FR-03 | `GET /api/v1/auth/me` returns the authenticated user. |
| FR-04 | All employee and department endpoints require authentication. Unauthenticated requests receive 401. |
| FR-05 | `GET /api/v1/employees` returns a paginated list with search, status filter, department filter, highlighted filter and whitelisted sorting. |
| FR-06 | `GET /api/v1/employees/{id}` returns one employee, or 404. |
| FR-07 | `POST /api/v1/employees` creates an employee, returning 201 or 422. |
| FR-08 | `PUT /api/v1/employees/{id}` fully updates an employee, returning 200, 404 or 422. |
| FR-09 | `DELETE /api/v1/employees/{id}` hard-deletes an employee, returning 204 or 404. |
| FR-10 | Every employee representation includes department `{id, name}`, `joining_date`, `status`, `years_of_service` and `is_highlighted`. |
| FR-11 | Department CRUD at `/api/v1/departments` with pagination, search and `employees_count`. Deleting a department with employees returns 409. |
| FR-12 | Every response uses the JSON envelopes defined in [API_SPECIFICATION.md](API_SPECIFICATION.md). |
| FR-13 | Failed login attempts are limited: 5 failed attempts per minute per normalised email + IP. Successful logins don't count and reset the counter. Authenticated API traffic is limited to 120 requests per minute per user. |
| FR-14 | **No public registration.** No registration endpoint exists. Administrator accounts are provisioned only by database seeding (env-driven `AdminUserSeeder`) or by an authorised operator with server access. |
| FR-15 | `employee_code` is entered by the administrator and validated by the backend (format and uniqueness). The backend never generates employee codes. |

## 4. Functional requirements — Flutter

| ID | Requirement |
|---|---|
| FF-01 | Login screen with email and password, field validation, error display and loading state. |
| FF-02 | Session restore on launch. Authenticated users go straight to the employee list. |
| FF-03 | Employee list, paginated with infinite scroll and an explicit "Load more" fallback, plus pull-to-refresh or a refresh button. |
| FF-04 | Highlighted employees get a green background tint and accent border, **plus** a "More than 5 years" badge with an icon and a semantic label. |
| FF-05 | Inactive employees show an "Inactive" status chip (text and icon, not colour alone). |
| FF-06 | Debounced search (350 ms). |
| FF-07 | Filters: status (all / active / inactive), department (the **complete** department list from the API, fetched across all pages; see AC-48), highlighted only. Filters combine with search. Clearing filters is supported. |
| FF-08 | Employee details page. |
| FF-09 | Create and edit employee forms with client-side validation that mirrors the API, and server validation errors mapped to fields. The department is chosen from a dropdown populated from `GET /departments`. The employee code is typed by the administrator. |
| FF-10 | Hard delete with a confirmation dialog that names the employee and states the deletion is permanent. |
| FF-11 | Logout. |
| FF-12 | Explicit loading, success, empty, error (with retry) and pagination-loading or pagination-error states. |
| FF-13 | Responsive layouts: compact (<600 dp), medium (600–1023 dp), expanded (≥1024 dp). |
| FF-14 | Session expiry (401 from any protected call) returns the user to login with a message. |
| FF-15 | Web supports deep links and browser refresh on every route. |
| FF-16 | Flutter consumes departments **read-only** (form dropdown and list filter). There are no department create, edit or delete screens in Flutter. |

## 5. Non-functional requirements

| ID | Category | Requirement |
|---|---|---|
| NFR-01 | Architecture | Clean Architecture boundaries as defined in [ARCHITECTURE.md](ARCHITECTURE.md). Dependency rule enforced by automated architecture tests. |
| NFR-02 | Testability | Time is injected (`Clock`). No test depends on the real current date. |
| NFR-03 | Security | Hashed passwords (bcrypt). Tokens stored in Keychain/Keystore on mobile. HttpOnly session cookie on web. No tokens in `localStorage`. CORS allow-list. No secrets committed. |
| NFR-04 | Performance | Employee list p95 under 300 ms for 10,000 employees on local hardware (indexed filters, no N+1 queries). |
| NFR-05 | Data integrity | FK, unique and NOT NULL constraints enforced by MySQL. Migrations are reversible. |
| NFR-06 | Accessibility | No information conveyed by colour alone. Text contrast meets WCAG AA. Semantic labels on badges and icons. |
| NFR-07 | Consistency | One JSON success envelope and one error envelope across the API. |
| NFR-08 | Code quality | Laravel Pint (PSR-12 / Laravel preset). `flutter analyze` with `flutter_lints` produces zero warnings. Small, focused classes. |
| NFR-09 | Portability | Android, iOS and Web are all **target** platforms of one Flutter codebase, with platform-compatible architecture and configuration. API base URL is supplied by `--dart-define-from-file`. No machine IPs in code. Local verification covers Android and Web only (see §7.1). |
| NFR-10 | Honesty | Tests are reported as passed only when actually executed. Results are recorded in `AI_DEVELOPMENT_LOG.md`. |

## 6. Assumptions and confirmed clarifications

Items marked **Confirmed** were approved in the Phase 1 PRD review (2026-12-01). The rest stand unless flagged as an outstanding question in [ROADMAP.md](ROADMAP.md#5-outstanding-questions).

| ID | Assumption / clarification |
|---|---|
| A1 | **Confirmed.** Business timezone is `Asia/Kolkata` (`BUSINESS_TIMEZONE`). Joining dates and the highlighting rule use date-only semantics. Stored timestamps (`created_at`, `updated_at`) are UTC. |
| A2 | **Confirmed.** There is a single Administrator role. Every authenticated user is an administrator with full access. There are no other roles, no permissions matrix and no RBAC. Accounts are provisioned only by seeding or an authorised operator. Public registration is disabled (FR-14). 403 is defined in the error contract but not emitted. |
| A3 | **Confirmed.** `employee_code` is entered by the administrator (format `^[A-Z0-9-]{3,20}$`, unique, validated by the backend). There is no automatic generation unless a later approved requirement changes this (FR-15). |
| A4 | Every employee belongs to exactly one department (`department_id` NOT NULL). |
| A5 | Employment status has exactly two values: `active` and `inactive`. |
| A6 | Email is unique per employee and case-insensitive. It is stored lowercased. |
| A7 | "Display all employees" means all employees are reachable through pagination. They are not returned in a single unbounded response. |
| A8 | **Confirmed.** Laravel provides complete Department CRUD APIs. Flutter consumes departments read-only (form dropdown and list filter) and has no department management screens (FF-16). |
| A9 | **Confirmed (C6).** The web application and API are deployed under compatible domains (same registrable domain), so Sanctum SPA cookie authentication is used for Web. Required configuration: [SECURITY_DESIGN.md §2.3](SECURITY_DESIGN.md#23-web-configuration-checklist-cookies-cors-csrf-stateful-domains). There is no silent fallback (§2.4). |
| A10 | **Confirmed.** Xcode is not installed in the development environment. Local iOS build, simulator execution and iOS verification are **excluded** from the locally verified acceptance criteria (§7.1). |
| A11 | **Confirmed (C7).** No database, database user or MySQL configuration is created or changed during specification. M1 requests explicit approval before any database setup. |
| A12 | **Confirmed (C8).** Backend testing uses `phpunit/phpunit ^13.4`, chosen on compatibility evidence with a verified fallback to the skeleton's `^12.5.12` ([PLATFORM_CONFIGURATION.md §1.3](PLATFORM_CONFIGURATION.md#13-decision-record-phpunit-version-phase-1-review-item-8)). |

## 7. Acceptance criteria

### Highlighting (backend authoritative)
- **AC-01** Given an active employee who joined 2020-12-01 and today is 2026-12-01, the API returns `is_highlighted: true` and `years_of_service: 6`.
- **AC-02** Given an active employee who joined 2021-12-01 and today is 2026-12-01 (exactly 5 years), the API returns `is_highlighted: false` and `years_of_service: 5`.
- **AC-03** Given an active employee who joined 2021-11-30 and today is 2026-12-01 (5 years 1 day), the API returns `is_highlighted: true` and `years_of_service: 5`.
- **AC-04** Given an inactive employee with 8 years of service, the API returns `is_highlighted: false`.
- **AC-05** Given an active employee who joined 2020-02-29: when today is 2025-02-28, `is_highlighted` is false; when today is 2025-03-01, it is true.
- **AC-06** `GET /employees?highlighted=true` returns exactly the employees for which the policy returns true, including on leap-day edge dates.
- **AC-07** The `employees` table has no column storing experience or highlight status.
- **AC-08** With the clock at instant `2026-11-30T20:00:00Z` (= 2026-12-01 01:30 in `Asia/Kolkata`), `joining_date = 2026-12-01` is **accepted** and `2026-12-02` is rejected with 422. This proves validation uses the business date, not UTC.
- **AC-09** For the same request, `meta.as_of`, every item's `is_highlighted` and `years_of_service`, the `highlighted` filter and `joining_date` validation all use one business date. With a test clock that changes date mid-request (simulated midnight), every one of them still uses the first date, and the clock is read exactly once. The leap and non-leap boundary rows in TESTING_STRATEGY §4 pass at both the policy and the API level.
- **AC-09a** A MySQL-backed equivalence test shows that the repository's `highlighted=true` and `highlighted=false` results exactly equal the domain policy's verdicts (and their complement) for active and inactive employees, across leap, non-leap and century dates (ADR-002 §6).

### Authentication
- **AC-10** Valid credentials with `device_name` return 200 with a bearer token. Invalid credentials return 401 `INVALID_CREDENTIALS`.
- **AC-11** Any `/employees` or `/departments` request without valid credentials returns 401 `UNAUTHENTICATED`.
- **AC-12** After logout, the same token returns 401, and other tokens of the same user remain valid. After web logout, the old session cookie returns 401.
- **AC-13** After five failed logins within one minute for the same normalised email (case and surrounding whitespace ignored) and IP:
  - the next login attempt returns `429 TOO_MANY_REQUESTS` with `Retry-After`;
  - this happens **without checking credentials**, so a correct password is refused too.
  Also:
  - Successful logins never count, and a success clears the counter.
  - Another IP or another email is unaffected.
  - Requests rejected by validation (`422`) don't count.
  - The limit lifts when the 60-second window expires.
- **AC-14** [Web] On Web, login sets an HttpOnly session cookie. No token is written to `localStorage` or `sessionStorage`.
- **AC-15** No registration route exists: `POST /api/v1/auth/register` returns 404. The only way to create an administrator is the seeder or an operator.
- **AC-16** A login from the configured stateful Web origin returns `{data: {user}}` with **no** `token` field, even when `device_name` is sent. A stateful request that also carries `Authorization: Bearer` returns `401 UNAUTHENTICATED` (M4 decision B). A login without `device_name` from a non-stateful request returns 422, and no token row is created. These tests verify mode selection only. They do **not** claim that non-official clients cannot obtain tokens (SECURITY_DESIGN §2.4).
- **AC-17** The Flutter Web auth repository discards a login response containing a `token` and returns `ConfigurationFailure`. Nothing is written to any storage.
- **AC-18** Mobile tokens are persisted only through `flutter_secure_storage`. The Flutter project does not depend on `shared_preferences` for auth (architecture test).
- **AC-19** A token's `expires_at` equals issue time + `AUTH_TOKEN_TTL_MINUTES` in both the response and the database. The token works 1 minute before expiry and returns 401 `UNAUTHENTICATED` 1 minute after.

### Employees API
- **AC-20** Creating with valid data returns 201 and the employee resource. A duplicate email or code returns 422 with field errors.
- **AC-21** A future `joining_date`, unknown `department_id`, invalid `status` or missing required field returns 422 with field errors.
- **AC-22** Deleting an existing employee returns 204. A subsequent GET returns 404, and the row is absent from the database.
- **AC-23** Search, status, department and highlighted filters combine with AND semantics. Pagination metadata is correct.
- **AC-24** A non-whitelisted `sort` value returns 422.
- **AC-25** Search matches first name, last name, combined "first last" name, email and employee code, case- and accent-insensitively. The inputs `%`, `_` and `!` match only literally. Surrounding and repeated whitespace is normalised.

### Departments API
- **AC-30** Deleting a department with employees returns 409 `DEPARTMENT_HAS_EMPLOYEES`, and the department still exists.
- **AC-31** A duplicate department name returns 422.

### Flutter

Verification labels: **[host]** = unit, BLoC or widget test on the development machine (covers shared code for all platforms). **[Web]** = verified locally on Chrome. **[Android]** = verified locally on the Android emulator. **iOS is not locally verified** for any criterion (§7.1).

- **AC-40** [host] Highlighted employees render the green treatment and the "More than 5 years" badge. Non-highlighted employees render neither (widget test).
- **AC-41** [host] Inactive employees render an "Inactive" chip (widget test).
- **AC-42** [host] Flutter contains no date arithmetic deciding highlight status. It is verified by an architecture test and code review.
- **AC-43** [host] The list shows loading, empty ("No employees match your filters"), error with retry, and load-more states (BLoC and widget tests).
- **AC-44** [Web] [Android] Create, edit and delete flows work end-to-end against the local API on Web (Chrome) and the Android emulator.
- **AC-45** [host] [Web] [Android] A 401 on any call returns the user to the login screen.
- **AC-46** [host] Layout adapts at 600 dp and 1024 dp breakpoints without overflow (widget tests at three sizes).
- **AC-47** [host] [Web] [Android] The employee form offers department selection from the API, and the list offers a department filter. No department management screens exist in Flutter.
- **AC-48** [host] The department dropdown and filter contain **all** departments when there are more than one page's worth (e.g. 150 departments → 2 pages of 100). More than 20 pages yields an explicit failure, never a truncated list.

### 7.1 Platform verification scope

| Platform | Target platform | Locally verified in this assessment | Evidence |
|---|---|---|---|
| Web (Chrome) | Yes | **Yes** | Manual run + `integration_test` on Chrome |
| Android (emulator) | Yes | **Yes** | Manual run + `integration_test` on emulator |
| iOS | Yes (project, configuration and architecture maintained) | **No. Pending an environment with Xcode installed.** | None. No iOS build, simulator run or iOS test result will be claimed. |

Platform-independent tests (unit, BLoC, widget) run on the host and cover the shared code used by all three platforms.

## 8. Traceability

| Requirement | Design | Tests |
|---|---|---|
| BR-1..BR-9 | ADR-002, ARCHITECTURE §3.3 | TESTING_STRATEGY §4, §5.1 |
| FR-01..FR-04, FR-13, FR-14 | ADR-003, SECURITY_DESIGN | TESTING_STRATEGY §5.5 |
| FR-05..FR-12 | API_SPECIFICATION, DATABASE_DESIGN | TESTING_STRATEGY §5.3–5.5 |
| FF-* | ADR-005, ARCHITECTURE §4 | TESTING_STRATEGY §6 |
| NFR-09 | PLATFORM_CONFIGURATION | Manual platform checklist |
