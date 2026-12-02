# Implementation Roadmap, Workflow, Risks & Open Questions

| | |
|---|---|
| Status | Draft. Updated for Phase 1 review clarifications C1–C8 and technical review TR1–TR6 (2026-12-01). Implemented through M11 and the UI redesign on the local branch chain; no formal final approval is recorded in this repository, so the status stays Draft pending human review (2026-12-02). |
| Last updated | 2026-12-01 |

## 1. Delivery process (AI-native, specification-driven)

```mermaid
flowchart LR
    U[1 Understand] --> S[2 Specify] --> A[3 Approve architecture]
    A --> I[4 Implement milestone<br/>small commits]
    I --> T[6 Automated tests<br/>actually executed]
    T --> R[5 AI self-review +<br/>/code-review]
    R --> H[7 Human validation<br/>PR review]
    H -->|changes requested| I
    H -->|approved| D[8 Document<br/>log + README]
    D --> I
```

Rules for every milestone:
1. Work only from approved specs. Any deviation is proposed explicitly, recorded as an ADR update, and approved before code changes.
2. One feature branch and one PR per milestone. Small logical commits inside it.
3. Before opening the PR: run all gates in [TESTING_STRATEGY.md §7](TESTING_STRATEGY.md#7-commands-and-gates), paste the real output summary into the PR, and append to `AI_DEVELOPMENT_LOG.md`.
4. The human reviews and merges. Claude never merges its own PRs.

## 2. Milestones

| M | Branch | Scope | Exit criteria |
|---|---|---|---|
| **M0** | `docs/phase-1-specification` | This specification set, README outline, AI log structure | Human approval of the docs |
| **M1** | `feat/backend-foundation` | `composer create-project laravel/laravel` (13.x) into `backend/`. PHPUnit `^13.4` per the decision record in PLATFORM_CONFIGURATION §1.3 (fallback `^12.5.12`). Pint, Larastan. `.env.example`, `.env.testing`. `BUSINESS_TIMEZONE=Asia/Kolkata` config. Remove unused skeleton tables. `install:api` (Sanctum). JSON-forced API errors and `ApiExceptionRenderer` skeleton. Architecture guard tests. **Database setup gate (C7):** present the exact `CREATE DATABASE` / `CREATE USER` / `GRANT` SQL for `zylu_ems`, `zylu_ems_testing` and `zylu`, and run it **only after explicit approval**. | `php artisan test`, Pint and Larastan pass on PHP 8.6, with PHPUnit runtime behaviour recorded. Migration round-trip on MySQL 26.10 (T3) verified. |
| **M2** | `feat/backend-domain-highlighting` | `CalendarDate` (explicit leap arithmetic), `Clock`, `SystemClock`, `FixedClock`, `SequenceClock`, request-scoped `BusinessDate` (scoped binding), `EmploymentStatus`, `Employee`, `Department`, `DepartmentRef`, `LongServiceHighlightPolicy` (**test-first**), domain exceptions, repository interfaces | Boundary matrix and cutoff-equivalence tests pass. Domain purity test passes. |
| **M3** | `feat/backend-persistence` | Migrations (departments, employees), Eloquent models, mappers, Eloquent repositories, factories, seeders (admin, departments, employees, boundary employees) | Repository, DB-constraint and **highlighted-filter database equivalence** tests pass. `migrate:fresh --seed` works. |
| **M4** | `feat/backend-auth` | Sanctum config, `Authenticator` port + `SanctumAuthenticator` (per-token `expires_at` from `AUTH_TOKEN_TTL_MINUTES`, current-token and session logout), Login/Logout/Me use cases, controller, rate limiters, CORS, stateful API, token pruning schedule | Auth feature tests pass: token, session, expiry and logout lifecycle |
| **M5** | `feat/backend-departments-api` | Department use cases, requests, resources, controller, routes | Department feature tests pass |
| **M6** | `feat/backend-employees-api` | Employee use cases, requests (including the sort whitelist), resources (`is_highlighted`, `years_of_service`, `as_of`), controller, routes, error envelope completed | Employee feature, validation, highlight-via-API and hard-delete tests pass. API manually exercised with curl and recorded in the log. |
| **M7** | `feat/frontend-foundation` | `flutter create` (android, ios, web) into `frontend/`. Lints. `config/*.json`. `AppConfig`. DI root. Dio factory, adapters and interceptors. Error mapping. `Result`/`Failure`. Theme + `StatusColors`. Breakpoints. go_router skeleton. Core widgets. Android debug network config. iOS ATS local networking. Architecture tests. | `flutter analyze` clean. Core unit tests pass. App boots on Chrome and the Android emulator. |
| **M8** | `feat/frontend-auth` | Auth domain, data and presentation. `SecureSessionStore` / `BrowserSessionStore`. XSRF on web. `AuthBloc` + redirect. Login page. Logout. | Auth unit, BLoC and widget tests pass. Login works on Chrome and Android against the local API. |
| **M9** | `feat/frontend-employee-list` | Departments (read, fetch-all-pages with a 20-page cap). Employees domain and data. `EmployeeListBloc` with search, filters and pagination. List page (responsive), card and table, badge, status chip, empty, error and load-more states. | BLoC and widget tests (including the 3 viewport sizes) pass |
| **M10** | `feat/frontend-employee-crud` | Detail page and BLoC. Form page and BLoC (create/edit, server field errors, date picker ≤ today). Delete with confirmation. List refresh on return. | Tests pass. Manual CRUD on Chrome and Android. |
| **M11** | `chore/release-hardening` | Integration tests (Chrome, Android). Accessibility pass. README complete, with iOS documented as "configured, verification pending an environment with Xcode". Final log. | All gates green on host, Chrome and Android. Acceptance criteria checklist completed with evidence. iOS explicitly listed as not verified (REQUIREMENTS §7.1). |

Dependencies: M1 → M2 → M3 → (M4, M5) → M6, and M7 → M8 → M9 → M10 → M11. M7 can start after M4 if parallelism is wanted, but the default is sequential.

## 3. Git conventions

**Before M0 can become a PR:** the repository has **no commits and no remote** (verified 2026-12-01). The proposed bootstrap is below. It needs your approval because it creates commits and needs a GitHub repository URL.

1. On `main`: commit `.gitignore` (root, backend, frontend patterns) with the message `chore: initialize repository`.
2. `git switch -c docs/phase-1-specification` → commit the docs → push → open the PR (needs a remote, Q4).

**Branch names:** `<type>/<short-kebab-description>`, where type is one of `feat`, `fix`, `docs`, `test`, `refactor`, `chore`.

**Commits** follow [Conventional Commits](https://www.conventionalcommits.org) with a scope:

```text
feat(backend): add LongServiceHighlightPolicy with leap-day handling
test(backend): cover highlighted filter on 29 February boundaries
feat(frontend): add EmployeeListBloc with debounced search
docs(adr): record SPA cookie auth decision for web
chore(frontend): configure Android debug cleartext for 10.0.2.2
```

Scopes: `backend`, `frontend`, `docs`, `adr`, `ci`, `repo`. Use the imperative mood, keep the subject at 72 characters or fewer, and use the body for the *why*.

**PRs**: title in commit style. The description includes the summary, the linked spec sections, the test commands with actual output, screenshots for UI work, and "not done / follow-ups". Squash-merge is not used, so the commit history inside milestones stays reviewable.

**Never committed:** `.env`, `*.local.json`, keystores, `prod.json`, IDE settings, `build/`, `vendor/`, `.dart_tool/`.

## 4. Risks and mitigations

| # | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| R1 | Highlight filter and badge disagree on leap-day dates | Medium (classic bug) | High (core requirement) | Single policy with a rolling cutoff (ADR-002). Exhaustive equivalence test. A prototype already verified 0 mismatches over 15M pairs. |
| R2 | Time-dependent flaky tests | High without a design | Medium | `Clock` injection. Boundary seeds relative to the clock. No `now()` in Domain or Application (architecture test). |
| R3 | Web SPA cookie auth misconfigured (CORS, stateful domains, cookie domain, XSRF) | Medium | High on Web | Fixed web port, `localhost` only. Configuration checklist (SECURITY_DESIGN §2.3). Session-mode and CORS feature tests. **No silent fallback:** misconfiguration fails loudly, and the web client rejects tokens (§2.4, AC-16/AC-17). |
| R4 | iOS cannot be verified (Xcode missing) | Certain (accepted scope, C3) | Medium | Excluded from locally verified acceptance criteria by approved decision. Platform-agnostic code and iOS config kept and reviewed. Shared logic covered by host-run tests. iOS documented as pending. No iOS result is ever claimed. |
| R5 | PHP 8.6 / MySQL 26.10 are very new | Low–Medium | Medium | Dependency resolution verified for PHPUnit 13.4 and 12.5 (PLATFORM_CONFIGURATION §1.3). Runtime behaviour is checked in M1 by actually running the suite. Incompatibilities are reported with the exact error, never worked around silently. |
| R13 | Validation and highlight disagree on "today" (UTC vs IST, or a request crossing midnight) | Medium without design | Medium | Request-scoped `BusinessDate` used by validation, use cases and `meta.as_of`. `BusinessDateSourceTest`. `SequenceClock` feature tests (AC-08, AC-09). |
| R14 | `BusinessDate` accidentally bound as a singleton (stale date across requests in long-running workers) | Low | Medium | `scoped()` binding. Scope-reset feature test. |
| R6 | Over-engineering a small app | Medium | Medium (reviewer perception) | Interfaces only at real boundaries (ADR-001). Each abstraction justified in docs. |
| R7 | `years_of_service = 5` shown with a highlight confuses users | Medium | Low | Badge text "More than 5 years". Do not display "5 yrs" next to the badge. Documented in API spec. |
| R8 | Business timezone boundary near midnight | Low | Low | Explicit `BUSINESS_TIMEZONE`. `meta.as_of` returned. Documented. |
| R9 | `LIKE '%term%'` search slows with growth | Low (assessment scale) | Low | Indexed filters narrow the rows first. FULLTEXT documented as the upgrade path. |
| R10 | Flutter `DateTime` timezone shift for `joining_date` | Medium | Medium | Parse as a date-only UTC value and format without conversion. Tested in model tests. |
| R11 | Secrets accidentally committed | Low | High | `.gitignore` from the first commit. `.env.example` placeholders. PR checklist. |
| R12 | AI-generated code not understood by the reviewer | Medium | High | Small milestones. Rationale in PRs and ADRs. AI log. Human approval gates. |

## 5. Outstanding questions

### Resolved in the Phase 1 PRD review (2026-12-01)

| # | Question | Decision |
|---|---|---|
| Q1 | Authorization model | Single Administrator role. No RBAC. Seeding or operator provisioning. Registration disabled (C1). |
| Q3 | iOS verification | iOS stays a target platform. Local iOS build and verification are excluded and documented as pending Xcode (C3). |
| Q5 | Business timezone | `Asia/Kolkata`, date-only rule, UTC timestamps (C5). |
| Q6 | Department screens in Flutter | None. Flutter is read-only (form selection and list filter). Laravel has full CRUD (C2). |
| Q7 | Employee code | Entered by the administrator, unique, validated by the backend. No generation (C4). |
| Q2 | Web hosting topology | Compatible domains assumed. Sanctum cookie auth for Web. No silent fallback (C6). |
| Q8 | Local database creation | Not during specification. M1 asks for explicit approval with the exact SQL first (C7). |

### Resolved in the technical review of ADR-002 and the API spec (2026-12-01)

| # | Topic | Decision |
|---|---|---|
| TR1 | One business date per request | Request-scoped `BusinessDate` (pure PHP, `$app->scoped()`) memoises `Clock::today()`. It is the only `Clock` consumer (ADR-002 §3). |
| TR2 | Date arithmetic and equivalence | Explicit integer arithmetic in `CalendarDate` (clamp 29 Feb → 28 Feb; cutoff rolls 29 Feb → 1 Mar). No implicit overflow. Pure and MySQL equivalence tests, active and inactive (ADR-002 §1, §6). |
| TR3 | Auth wording | The official web client never sends `device_name`, rejects tokens and never stores tokens in browser storage. The API is documented as **not** preventing other credentialed clients from getting tokens. CORS is not access control (SECURITY_DESIGN §2.4). |
| TR4 | Token lifecycle | Per-token `expires_at` = issue + `AUTH_TOKEN_TTL_MINUTES` (7 d). `sanctum.expiration` stays `null`. Expired → 401. Current-token delete on logout. Session invalidate + CSRF regenerate. Tested with time travel (SECURITY_DESIGN §2.1). |
| TR5 | Search on derived full name | `CONCAT(first_name, ' ', last_name) LIKE` plus the individual columns. Explicit `ESCAPE '!'`. Whitespace normalisation. ai_ci collation (API_SPECIFICATION §5.2.1). |
| TR6 | Complete department list | Flutter fetches all pages (`per_page=100`) with a 20-page cap that fails explicitly. No new endpoint (API_SPECIFICATION §6.2). |

### Still open

| # | Question | Default if not answered |
|---|---|---|
| Q4 | Git: may I create the initial commit on `main` and the `docs/phase-1-specification` branch? Which GitHub repository (remote URL) should PRs target? | Wait for your instruction. No commits or branches have been made (Phase 1 review item 10). |
