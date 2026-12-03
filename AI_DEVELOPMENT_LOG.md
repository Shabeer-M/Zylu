# AI Development Log

This log records how Claude Code (the AI coding agent) and the human developer built this project: important prompts, AI-generated work, architectural decisions, human reviews, corrections and **test results that were actually executed**.

## Conventions

- One entry per working session or milestone step, newest at the bottom.
- **Test results** are copied from real command output. If something was not run, the entry says so and why.
- **Human review** is filled in by the human reviewer, or recorded by the agent quoting the human's decision.
- Prompts are summarised. Long prompts are quoted only where the wording matters.

### Entry template

```markdown
## YYYY-MM-DD — <Milestone / topic>

**Prompt (summary):** …
**Agent:** Claude Code (<model>)
**Work produced:** files / branches / commits
**Decisions:** … (link ADRs)
**Commands executed:** …
**Test results:** <command> → <real summary output> | Not run: <reason>
**Issues / corrections:** …
**Human review:** Pending | Approved | Changes requested — <notes>
```

## Decision index

| Date | Decision | Record |
|---|---|---|
| 2026-12-01 | Strict-but-pragmatic Clean Architecture | ADR-001 (proposed) |
| 2026-12-01 | Highlight rule: clamped anniversaries, rolling cutoff, injected Clock, business timezone | ADR-002 (proposed) |
| 2026-12-01 | Sanctum: tokens on mobile, SPA cookies on web | ADR-003 (proposed) |
| 2026-12-01 | Database: departments FK RESTRICT, DATE joining_date, ENUM status, MySQL tests | ADR-004 (proposed) |
| 2026-12-01 | Flutter: feature-first, sealed Result, factory BLoCs, go_router | ADR-005 (proposed) |

---

## 2026-12-01 — Phase 0: Project understanding

**Prompt (summary):** Human provided the project context and engineering standards (Flutter Clean Architecture with BLoC/get_it/Dio, Laravel Clean Architecture, MySQL, REST, testing expectations, AI-native process) and asked for understanding, proposed architecture, risks, questions and sequence, with **no files or code**.
**Agent:** Claude Code (Claude Opus 5.5)
**Work produced:** Conversational response only. The repository was inspected read-only (empty `backend/`, `frontend/`, `docs/`; empty README and log; no commits).
**Decisions proposed:** Backend authority for `is_highlighted`. Rule placed in a Domain policy with an injected Clock. Database filter to share the policy's cutoff. Non-colour highlight indicator.
**Questions raised:** Meaning of "more than five years", leap-day handling, status representation, future joining dates, department normalisation, delete semantics, Flutter scope, auth, platforms, versions, Git workflow.
**Test results:** Not applicable (no code).
**Human review:** Answered in the Phase 1 brief (approved decisions D1–D12).

## 2026-12-01 — Phase 1: Specification & architecture

**Prompt (summary):** Phase 1 brief with approved decisions (strict >5 calendar years, 29 Feb → 28 Feb, departments table, hard delete, full Flutter CRUD, search, filters, pagination, Sanctum, Android/iOS/Web, feature branches and milestone PRs). Asked for the specification set under `docs/`, a README outline, the log structure, a roadmap and acceptance criteria, plus a toolchain compatibility check. **No implementation, installs, migrations or config changes.** (The first paste was truncated; the agent stopped and asked for the remainder rather than assuming it.)
**Agent:** Claude Code (Claude Opus 5.5)

**Commands executed (read-only):**
- `php -v`, `php -m`, `composer --version`, `flutter --version`, `dart --version`, `flutter doctor`, `mysql --version`, `mysqladmin ping`, `SELECT VERSION(), @@time_zone, …`, `brew services list`, `lsof -iTCP:3306`, `git log` / `git remote -v`.
- Registry queries (HTTP GET only): Packagist for `laravel/framework`, `laravel/laravel`, `laravel/sanctum`, `laravel/pint`, `phpunit/phpunit`, `pestphp/pest`, `larastan/larastan`, `nesbot/carbon`. pub.dev for `flutter_bloc`, `bloc`, `bloc_concurrency`, `get_it`, `dio`, `equatable`, `bloc_test`, `mocktail`, `flutter_secure_storage`, `go_router`, `intl`, `web`, `flutter_lints`. Laravel 13.x CI workflow (PHP matrix) and skeleton `composer.json` / `.env.example`.

**Findings:**
- PHP 8.6.0, Composer 2.11.3, MySQL 26.10.0 (running, IST system timezone), Flutter 3.47.9 / Dart 3.13.7, Android SDK 36.1.0, Chrome OK.
- **Xcode not installed** → iOS cannot be built locally (T1/Q3).
- Laravel 13.44.1 requires PHP ^8.3. Laravel's own CI covers PHP 8.6 with PHPUnit 13.3. The skeleton pins PHPUnit ^12.5, so the plan bumps it to ^13.4 (T2).
- No git commits and no remote yet (Q4).

**Verification performed:** A throwaway Python prototype (scratchpad, not part of the repo) checked that the "rolling" query cutoff (`today − 5y`, with 29 Feb → 1 Mar) is equivalent to the per-employee rule (`today > joining + 5y`, with 29 Feb → 28 Feb). Result: **15,008,442 (joining, today) pairs, 0 mismatches**. A naive cutoff that clamps to 28 Feb gives **2 mismatches**. This finding shaped ADR-002 and becomes a PHP test in M2.

**Work produced (uncommitted, pending approval):**
- `docs/PRD.md`, `docs/REQUIREMENTS.md` (business rules, FR/FF/NFR, assumptions, acceptance criteria), `docs/API_SPECIFICATION.md`, `docs/DATABASE_DESIGN.md`, `docs/ARCHITECTURE.md`, `docs/TESTING_STRATEGY.md`, `docs/SECURITY_DESIGN.md`, `docs/PLATFORM_CONFIGURATION.md`, `docs/ROADMAP.md` (milestones, Git conventions, risks, open questions)
- `docs/adr/ADR-001` … `ADR-005`
- `README.md` (outline), `AI_DEVELOPMENT_LOG.md` (this structure)

**Decisions:** See the decision index above (all *proposed*).
**Refinements to the brief's proposed structures:** Domain/Shared (CalendarDate, Clock, Pagination), Application Auth port (`Authenticator`), no Domain/Auth, Flutter `core/routing`, `core/session`, `core/pagination`, `core/widgets`, `config/*.json`. Rationale in ARCHITECTURE §3.2 and §4.2.
**Test results:** Not applicable (documentation phase; no application code exists).
**Human review:** See next entry.

## 2026-12-01 — Phase 1 review: PRD approved with clarifications C1–C8

**Prompt (summary):** Human reviewed `docs/PRD.md` and approved it with clarifications. The review arrived in two parts: the first message was cut off mid-item 5, and the agent asked for the rest before applying it. Human decisions:
- **C1, Administrator role:** a single Administrator role. No extra roles, permissions matrix or RBAC. Accounts are provisioned through seeding or an authorised operator. Public registration is disabled.
- **C2, Departments:** complete Department CRUD APIs in Laravel. Flutter is read-only (selection in employee forms, filter in the list). No department management screens.
- **C3, iOS:** Android, iOS and Web remain targets. Xcode is not installed, so local iOS build, simulator and verification are excluded from the locally verified acceptance criteria. Never claim iOS passes. Document iOS as pending Xcode. Verify Android and Web.
- **C4, Employee codes:** entered by the administrator, unique, validated by the backend. No generation.
- **C5, Timezone:** `Asia/Kolkata` business timezone, used consistently by the Clock and the policy. Date-only semantics. UTC timestamps. The anniversary calculation and the database filter share identical business-date semantics. 29 Feb → 28 Feb. Leap and non-leap boundary tests. No 365-day approximations.
- **C6, Web auth and hosting:** keep Sanctum cookie auth for Web, deployed under compatible domains. Document the cookie, CORS, CSRF and stateful-domain configuration. Mobile uses bearer tokens in secure storage. No tokens in `localStorage`. Any fallback must be documented and tested, never a silent weakening.
- **C7, Database setup:** no DB or user creation and no MySQL configuration changes during specification. Explicit approval is required before M1 DB setup.
- **C8, PHPUnit:** verify Laravel 13.44 / PHP 8.6 / PHPUnit 13.4 / testing deps. No blind override of starter constraints. Record the decision.
- **Execution boundaries (item 10):** documentation only. No code, dependency installs, migrations, DB changes, machine settings, commits or branches. Do not start M1.

**Agent:** Claude Code (Claude Opus 5.5)

**Commands executed (read-only or scratch-only):**
- Packagist metadata queries for `require`/`conflict` of `laravel/framework`, `nunomaduro/collision`, `laravel/pao`, `mockery/mockery`, `phpunit/phpunit`, `larastan/larastan`, `phpstan/phpstan`, `laravel/pint`, `laravel/pail`, `laravel/tinker`, `fakerphp/faker`, `laravel/sanctum`.
- `composer update --dry-run --no-plugins --no-scripts` on throwaway `composer.json` files in the session scratch directory (outside the repo), once with `phpunit ^12.5.12` and once with `^13.4`. Both resolved with no conflicts (PHPUnit 12.5.45 and 13.4.8 respectively). No `vendor/` or lock file was produced.
- `flutter pub get --dry-run` on a throwaway `pubspec.yaml` in the scratch directory. Resolved with no conflicts. No lock file or `.dart_tool` was produced.
- A link and anchor checker over all 16 documents (scratch script): 47 internal links, 0 problems.

**Decisions incorporated:**
- PHPUnit `^13.4` chosen on evidence (Laravel's PHP 8.6 CI uses PHPUnit 13.3, no declared conflicts, dry-run resolution OK), with the verified fallback `^12.5.12`. Runtime confirmation is deferred to the M1 test run. Recorded in PLATFORM_CONFIGURATION §1.3.
- One business date per request. A custom `JoiningDateNotInFuture` rule replaces Laravel's `before_or_equal:today` (ADR-002 §7). `BusinessDateSourceTest` architecture test.
- Web auth checklist (SECURITY_DESIGN §2.3) and an explicit no-silent-fallback policy (§2.4). The web client never sends `device_name` and rejects token responses (`ConfigurationFailure`). The in-memory-token mode is documented but not built.
- Platform verification labels on the acceptance criteria ([host] / [Web] / [Android]). iOS is not locally verified.

**Consistency issues found and fixed:**
1. `joining_date ≤ today` validation would have used UTC via Laravel's `today` keyword, disagreeing with the IST business date between 00:00 and 05:30. Fixed with the Clock-based rule and AC-08.
2. Dev `SESSION_DOMAIN=localhost` can be rejected by browsers. Changed to empty (host-only cookie) in the env example and the dev/prod table.
3. Physical-device Android instructions referenced `127.0.0.1` without a matching committed config. Added `config/dev.android-device.json` (`adb reverse`).
4. Web must use `localhost` for both origins. Mixing in `127.0.0.1` breaks same-site cookies. Now documented.
5. Earlier fallback wording ("in-memory token fallback") read as an automatic degradation. Replaced with a documented-not-built option that requires an ADR, approval, a flag and tests.
6. Stale status lines, stale open-question references (Q2, Q8) and assumption ordering in REQUIREMENTS were corrected.

**Observation:** `docs/API_SPECIFICATION.md` was re-indented by two spaces on every line outside the agent's edits (probably an editor action). It still renders correctly. The agent matched the indentation in its own inserted lines and did not revert it, and has flagged it for the human.

**Work produced (uncommitted):** PRD (§9 C1–C8), REQUIREMENTS, API_SPECIFICATION, ARCHITECTURE, DATABASE_DESIGN, SECURITY_DESIGN, PLATFORM_CONFIGURATION, TESTING_STRATEGY, ROADMAP, ADR-002, ADR-003, ADR-004, README, this log.
**Test results:** Not applicable. No application code exists. Dependency dry runs are resolution checks, not tests.
**Human review:** PRD approved with clarifications. Final approval of the full specification set and permission to start M1 are pending.

## 2026-12-01 — Phase 1 technical review: ADR-002 and API specification (TR1–TR6)

**Prompt (summary):** Human approved the design in principle and requested corrections before final spec approval:
- TR1: a request-scoped business date (Clock read once per request, shared by highlighting, completed years, filter, validation and `meta.as_of`; safe across midnight; Domain stays framework-free).
- TR2: explicit `CalendarDate` arithmetic (29 Feb clamp, 1 Mar rolling cutoff, no implicit PHP/Carbon overflow), plus tests for exact 5 years, 5 years + 1 day, leap/non-leap and active/inactive, and a **database-level** equivalence test of the SQL filter against the policy.
- TR3: accurate auth wording. Do not claim a browser can never receive a token. Document client obligations and real security boundaries.
- TR4: token lifecycle (expiration config, `expires_at` generation, rejection, logout, session invalidation, tests).
- TR5: search on derived `full_name`, wildcard escaping, collation.
- TR6: complete department list for Flutter despite pagination.

Documentation only. No code, installs, DBs, migrations, commits or branches.

**Agent:** Claude Code (Claude Opus 5.5)

**Verification performed (read-only):** Fetched the Sanctum v4.5.0 sources (`src/Guard.php`, `src/HasApiTokens.php`, `config/sanctum.php`, `PruneExpired.php`) from GitHub into the session scratch directory to ground TR4. Confirmed:
- The guard rejects tokens whose `expires_at` is past, **and** tokens older than `sanctum.expiration` when set.
- The shipped `sanctum.expiration` is `null`, with **no env variable**.
- Cookie sessions authenticate with a `TransientToken`.
- `sanctum:prune-expired --hours` deletes tokens whose `expires_at` is more than that many hours past.

**Correction to earlier docs:** the previous spec implied `SANCTUM_EXPIRATION` drove expiry. That was inaccurate for the shipped config. It is now `AUTH_TOKEN_TTL_MINUTES` → per-token `expires_at`, with `sanctum.expiration` left `null` as the single mechanism.

**Decisions:**
- TR1: `App\Application\Shared\BusinessDate` (pure PHP) memoises `Clock::today()`. It is bound with `$app->scoped()` in the Infrastructure provider, is the only `Clock` consumer (architecture test), and is read by use cases and `JoiningDateNotInFuture`. The policy takes `today` as a parameter. Tested with `SequenceClock` (simulated midnight) and a scope-reset test. Alternative "store the date on the Request in middleware" was rejected because it couples Application to HTTP and doesn't cover CLI or jobs.
- TR2: integer-based `addYearsClamped` / `subYearsRolling` with explicit Gregorian leap rules (incl. 1900/2100). A static test forbids `modify`/`DateInterval`/Carbon in `CalendarDate`. A MySQL equivalence test covers ~5,800 active and inactive rows over many leap, non-leap and century "today" values, comparing true-set, false-set, disjointness and union.
- TR3: rewritten in API_SPECIFICATION §4.1, SECURITY_DESIGN §2.4 (renamed "Web client guarantees and security boundaries") and ADR-003. It now states that credentialed clients can always request tokens, CORS is not access control, and XSS can still ride a live cookie session.
- TR4: SECURITY_DESIGN §2.1 table plus a test plan (freezeTime/travel, `forgetGuards()`, same-device replacement, current-token-only logout, session invalidation, prune).
- TR5: OR of `LIKE` on the individual columns and `CONCAT(first_name, ' ', last_name)` with an explicit `ESCAPE '!'`. Whitespace normalisation. ai_ci collation gives case- and accent-insensitive matching. Reverse name order is explicitly not supported.
- TR6: Flutter fetches all department pages (`per_page=100`), de-duplicates, and fails explicitly past a 20-page cap. No new endpoint.

**Documents changed:** ADR-002 (rewritten, sections renumbered), ADR-003, ADR-005, API_SPECIFICATION, SECURITY_DESIGN, ARCHITECTURE, DATABASE_DESIGN, TESTING_STRATEGY, REQUIREMENTS (BR-5, BR-13, FF-07, AC-09, AC-09a, AC-12, AC-16, AC-19, AC-25, AC-48), ROADMAP (TR table, M2/M3/M4/M9, R13/R14), PLATFORM_CONFIGURATION (env var).

**Consistency:** all references to ADR-002 sections were updated after renumbering. The earlier log entry's mention of "ADR-002 §7" refers to the pre-renumbering document; that content is now §3 and §9. Link checker: 49 internal links, 0 problems.

**Test results:** Not applicable (documentation only).
**Human review:** Pending.

## 2026-12-01 — Publish Phase 1 to GitHub

**Prompt (summary):** Human created `github.com/Shabeer-M/Zylu` (public) and authorised the initial commit and push of the Phase 1 documentation.
**Agent:** Claude Code (Claude Opus 5.5)
**Work:**
- Inspected the repository (no commits, no remote) and scanned all files for secrets and personal data: only placeholders found.
- Created the root `.gitignore`.
- Asked the human for the git author identity, because the repository is public. Chose the GitHub noreply address, set in **repository-local** config only.
- Commit `ac21e76` — `chore(docs): add Phase 1 project specifications` (17 files).

**Issues:** the first `git push` failed because the machine had no GitHub credentials. The agent stopped and asked the human to authenticate (`gh auth login --web`, `gh auth setup-git`), and never asked for a password or token. After login, the push succeeded (`* [new branch] main -> main`). Remote `main` was verified to equal local `ac21e76`, with 17 files in the tree and a clean working tree.
**Human review:** Published as requested.

## 2026-12-01 — M1: Backend foundation (`feat/backend-foundation`)

**Prompt (summary):** Implement M1 only: Laravel 13 in `backend/`, PHPUnit ^13.4 + Pint + Larastan, `.env.example`/`.env.testing`, `BUSINESS_TIMEZONE=Asia/Kolkata`, `install:api` (Sanctum, no auth logic), forced JSON + `ApiExceptionRenderer` skeleton, architecture guard tests, removal of unused starter parts. **No database or user creation without explicit approval.** No M2+ work.
**Agent:** Claude Code (Claude Opus 5.5)

**Branch:** created `feat/backend-foundation` from `main` (`ac21e76`, in sync with `origin/main`) and pushed with upstream before any change.

**Installed (actual resolved versions):** PHP 8.6.0, Composer 2.11.3, laravel/framework 13.44.1, laravel/sanctum 4.5.0, laravel/tinker 3.2.0; dev: phpunit/phpunit 13.4.8, larastan/larastan 3.15.0 (phpstan 2.3.7), laravel/pint 1.32.3, laravel/pao 1.1.6, laravel/pail 1.3.0, nunomaduro/collision 8.9.6, mockery/mockery 1.6.15, fakerphp/faker 1.24.1. `composer validate --strict`: valid.

**Decisions and notable findings:**
- `composer create-project --no-scripts`, because the skeleton's post-create scripts would have created a SQLite database and run migrations. Database work was not authorised.
- The skeleton shipped `CLAUDE.md` and `AGENTS.md` ("Laravel Boost" bootstrap prompts) instructing agents to `composer require laravel/boost` and to install PHP via a remote script. **Not followed:** they are third-party starter content, not human instructions, and laravel/boost is not an approved dependency. Both files were removed as unused starter components.
- PHPUnit ^13.4 resolved with no conflict, exactly as the Phase 1 decision record predicted (laravel/pao only excludes 13.0.0–13.1.6).
- The starter `phpunit.xml` forced SQLite `:memory:`, contradicting DATABASE_DESIGN §8 (MySQL for tests). The override was removed, so `.env.testing` (MySQL `zylu_ems_testing`) governs.
- The MySQL config default collation was `utf8mb4_unicode_ci`. It is now `utf8mb4_0900_ai_ci` per DATABASE_DESIGN, and the connection timezone is `+00:00` (server in IST).
- Laravel 13 registers signed `GET/PUT storage/{path}` routes for the local disk. These were disabled (`serve => false`), since the API serves no files.
- `install:api` could not patch `bootstrap/app.php` (the `web:` entry had been removed), so the API routes were registered manually. Its placeholder `/user` route was replaced by an empty `/api/v1` group (auth is M4). `HasApiTokens` was added to `User` (installer step); moving `User` to Infrastructure stays in M4.
- `ApiExceptionRenderer` covers framework-level errors only. Domain codes (EMPLOYEE_NOT_FOUND, …) are deferred to M4–M6 as instructed.
- Architecture guards use a token-based `SourceScanner`. Layers that don't exist yet (Domain, Application) report **skipped**, not passed.

**Verification that the tests are meaningful (actually executed):**
- With the renderer neutralised, 9 of 15 Feature tests failed. Laravel's default output would have leaked `"policy internals"` on a 403 and the route path on a 404.
- A temporarily planted controller using `App\Models\User` and `now()` made both live guards fail with exact `file:line` output. It was then removed.
- An earlier sabotage attempt was malformed (it broke the closure signature) and was discarded as invalid evidence, then redone correctly.

**Commands executed and results (final state of the branch):**
- `vendor/bin/phpunit` → 40 tests, 36 passed, 4 skipped, 90 assertions, 0 failures. Skipped: DomainIsFrameworkFree, ApplicationLayer, and BusinessDateSource for Domain and Application ("introduced in M2").
- `vendor/bin/pint --test` → passed.
- `vendor/bin/phpstan analyse` (level 6) → initially **3 errors in test code**: numeric-string data-provider keys silently becoming ints, and a fake model class string. Fixed at the root, then 0 errors.
- `composer validate --strict` → valid.
- Boot check (`php artisan serve` on 127.0.0.1:8765): `GET /up` → 200. `GET /api/v1/nope` with `Accept: text/html` → 404 `application/json` `{"message":"The requested resource was not found.","code":"NOT_FOUND"}`. `GET /sanctum/csrf-cookie` → **500**: the log shows `Access denied for user 'zylu'@'localhost'`, because the session driver needs the not-yet-approved database. This is expected until database setup.
- **Not run at the time of this entry:** the MySQL migration round-trip. It was completed after approval; see "M1: database setup and verification" below.

**Database inspection (read-only):** connected as `root@localhost`; server 26.10.0; `collation_server=utf8mb4_0900_ai_ci`; `sql_mode` includes `STRICT_TRANS_TABLES`; `skip_name_resolve=0` (so TCP 127.0.0.1 maps to `'zylu'@'localhost'`, confirmed by the error above); no `validate_password` component; **no existing `zylu_ems`, `zylu_ems_testing` databases or `zylu` user**.

**Database setup SQL proposed for approval** (approved and executed later; see the next entry):
```sql
CREATE DATABASE zylu_ems         CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
CREATE DATABASE zylu_ems_testing CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
CREATE USER 'zylu'@'localhost' IDENTIFIED BY '<password>';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, DROP, INDEX, REFERENCES ON zylu_ems.*         TO 'zylu'@'localhost';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, DROP, INDEX, REFERENCES ON zylu_ems_testing.* TO 'zylu'@'localhost';
```

**Follow-up:** completed in the next entry (database created, round-trips passed, `/sanctum/csrf-cookie` returns 204).
**Human review:** Database setup SQL approved by the human (see next entry).

## 2026-12-01 — M1: database setup and verification

**Prompt (summary):** Human explicitly approved the proposed SQL and asked for a cryptographically secure password stored only in the git-ignored `backend/.env` (never printed, logged or committed), a migration round-trip on both databases, and verification of `/sanctum/csrf-cookie`. No M2.
**Agent:** Claude Code (Claude Opus 5.5)

**Execution:**
- Re-checked for conflicts (none) and confirmed `backend/.env` is git-ignored and untracked before writing.
- A scratch script generated the password with Python `secrets` (256 bits) and passed the approved SQL to `mysql` via **stdin**, so the password never appeared in arguments, the process list or output. It wrote `DB_PASSWORD` into `backend/.env` only after MySQL succeeded. **The password is not recorded here or anywhere in Git.**

**Database creation:** `zylu_ems` and `zylu_ems_testing` were created with `utf8mb4` / `utf8mb4_0900_ai_ci`. The user `zylu@localhost` (`caching_sha2_password`) has `GRANT USAGE ON *.*` (no global privileges) plus `SELECT, INSERT, UPDATE, DELETE, CREATE, DROP, REFERENCES, INDEX, ALTER` on each of the two databases only. No other users, privileges or server settings were changed.

**Migration round-trip (both databases independently; `zylu_ems_testing` via `--env=testing` with `DB_PASSWORD` exported in the shell):**
- `db:show` reported the connection as `mysql`, host `127.0.0.1`, user `zylu`, with the expected database name and 0 tables.
- `migrate` ran 3 migrations, all DONE. Tables: `cache, cache_locks, migrations, personal_access_tokens, sessions, users`.
- `migrate:rollback` rolled back 3, all DONE. `migrate:status` showed all Pending, and only `migrations` remained.
- `migrate` again ran 3, all DONE. Final `migrate:status` showed 3 Ran, with the same 6 tables.
- Final schema: all tables are InnoDB with `utf8mb4_0900_ai_ci`, and `personal_access_tokens` has indexes on `token` and `expires_at`.
- Live session check through the app: `zylu_ems` / `zylu@localhost` / `time_zone +00:00` / `utf8mb4_0900_ai_ci`; under the testing env, `zylu_ems_testing` / `+00:00`. Migrating the testing database left `zylu_ems` unchanged.

**Sanctum CSRF endpoint:** `GET /sanctum/csrf-cookie` returned **HTTP 204** (previously 500 because the database was missing). `XSRF-TOKEN` is readable by JS with `samesite=lax`. `zylu-ems-session` is `httponly` with `samesite=lax`. Both are host-only (no `Domain`), have no `Secure` flag (HTTP in development) and `Max-Age=7200`. One row was written to `zylu_ems.sessions`. No code changes were needed.

**Checks after setup:** PHPUnit 40 tests (36 passed, 4 skipped M2 guards); Pint passed; Larastan level 6 at 0 errors; `composer validate --strict` valid; boot OK (Laravel 13.44.1, PHP 8.6.0).
**Git safety:** the password appeared in 0 tracked files and 0 commits across all history (checked by value, without printing it).
**Notes:** M1 tests do not use the database. From M3, database tests need `DB_PASSWORD` exported in the shell, because the committed `.env.testing` holds no secret.
**Human review:** Database setup approved and executed. Documentation updated before PR review.

## 2026-12-01 — PR #1: self-review and correction of four Medium findings

**Review:** At the human's request the agent reviewed PR #1 (its own work), disclosing that it was not independent and backing every finding with an executed check. **No Critical or High findings.** Four Medium findings; recommendation REQUEST CHANGES; ten Low findings deferred.
**Prompt (summary):** Fix the four Medium findings on `feat/backend-foundation` only. Use the existing database setup without modifying `zylu_ems`. No M2, no merge, no Low findings unless needed.
**Agent:** Claude Code (Claude Opus 5.5)

**Baseline:** snapshot of `zylu_ems` (tables, row counts, `CHECKSUM TABLE ... EXTENDED`) before any change.

**M3, PHP constraint (`edfb6f6`):**
- `composer.json` `"php": "^8.3"` → `"^8.4.1"`. The locked Symfony 8.2 runtime components and PHPUnit 13.4 require PHP ≥ 8.4.1.
- `composer update --lock` reported "Nothing to modify in lock file": only `content-hash` and `platform.php` changed.
- README and PLATFORM_CONFIGURATION §1/§1.4 explain why.

**M1, test database safety (`60f931a`):**
- **Key finding:** `<env name="DB_DATABASE" force="true">` alone did **not** stop an exported `DB_DATABASE=zylu_ems`. Laravel reads `$_SERVER` first and PHPUnit's `<env>` doesn't overwrite it. Adding `<server ... force="true">` fixed it (verified for `DB_DATABASE`, `DB_CONNECTION` and both together).
- `TestingDatabaseGuard`, called in `Tests\TestCase::setUpTraits()` before Laravel boots the database traits, requires mysql/mysql/`zylu_ems_testing` and uncached configuration. It reads configuration only and never connects.
- **Tests:** unit tests for the rule; in-process checks of the effective connection and actual `SELECT DATABASE()`; PHPUnit **subprocess** tests:
  - hostile exports still resolve to `zylu_ems_testing`, with configuration asserted before connecting;
  - a `RefreshDatabase` probe with a non-existent unsafe database aborts with the guard message and never reaches "Unknown database".
- **Sabotage checks:** removing the `<server>` forcing, or the guard call, made the matching test fail. Files were restored byte-for-byte.

**M4, seeded login (`799128a`):** `DatabaseSeeder` no longer creates `test@example.com` / factory password. A comment points to the environment-driven admin seeder; none was implemented early. `DatabaseSeederTest` seeds `zylu_ems_testing` in a rolled-back transaction and asserts no users. `db:seed --env=testing` left users at 0 → 0.

**M2, architecture guards (`624fcc0`):**
- Domain and Application rules now also forbid Laravel's 47 facade aliases, read from `Facade::defaultAliases()`. None collides with a PHP built-in.
- `SourceScanner` detects all listed clock functions, relative or no-argument date construction (including `new X` without parentheses), Carbon `parse`/`make`/`create()`/`createFrom*`, `createFromFormat` without `!`/`|`, and SQL clock functions in strings. Absolute ISO dates and `@timestamps` stay allowed.
- **Fixtures:** 24 annotated violations, an allowed-construction fixture, and a fully-qualified-alias fixture. Limitations are documented.
- **Proof:** the original review probe is now fully detected, and with the old scanner and rules swapped back in, the three new detection tests fail.
- One style fix applied by Pint (an imported class in a docblock).

**Results (final state):**
- PHPUnit: 58 tests. 54 passed and 4 skipped (M2 layer guards) with `DB_PASSWORD` exported; 52 passed and 6 skipped without it. Same result with hostile `DB_DATABASE=zylu_ems DB_CONNECTION=sqlite` exports.
- Pint passed; Larastan level 6 at 0 errors; `composer validate --strict` valid.
- Boot: `/up` 200; unknown API route returns the JSON 404. `/sanctum/csrf-cookie` was deliberately not re-run, because it writes a session row into `zylu_ems`.

**Development database:** after all work, the `zylu_ems` snapshot (tables, row counts, extended checksums) is **identical** to the baseline. The probe database `zylu_ems_guard_probe_does_not_exist` was never created.
**Deferred Low findings:** L1–L10 from the review (skeleton package name and SQLite create-project script; config referencing removed tables; legacy timezone aliases; skip-forever risk; bare `/api` path; 422 message wording; weak non-API assertion; committed test `APP_KEY`; `composer dev` needs Node; deferred `.env.example` keys).
**Human review:** Pending re-review of PR #1.


## 2026-12-01 — M2: Backend domain and long-service highlighting (`feat/backend-domain-highlighting`)

**Prompt (summary):** M1 merged (PR #1, `1a7b16d`). Implement M2 only: `CalendarDate`, the `Clock` abstraction, `LongServiceHighlightPolicy`, employment status, the employee domain model, value objects, application services with an injected clock and one business date per operation, and tests (test-first). Make Domain and Application guards mandatory (L4). No persistence, APIs, auth or Flutter. **Do not access the development database.**
**Agent:** Claude Code (Claude Opus 5.5)

**Preconditions:** `origin/main` contains the M1 merge commit `1a7b16d`. Branch created from it and pushed with upstream. A first combined command also tried a read-only snapshot of `zylu_ems`; the permission system blocked it (the task forbids accessing that database) and it was dropped. Nothing in M2 touched `zylu_ems`. The only database access was the test suite's guarded `zylu_ems_testing` connection.

**Implemented:**
- `Domain/Shared/Time`: `CalendarDate` (integers plus `checkdate()`, explicit Gregorian leap rule, `addYearsClamped` with 29 Feb → 28 Feb, `subYearsRolling` with 29 Feb → 1 Mar, strict `fromString`, years 0001–9999, immutable), `Clock`, `InvalidCalendarDate`.
- `Domain/Employee`: `EmploymentStatus` (backed enum), `DepartmentRef`, `Employee` (immutable; invariants; no derived fields), `InvalidEmployee`, `LongServiceHighlightPolicy` (`isHighlighted`, `completedYears`, `fifthAnniversary`, `qualifyingJoinedBefore`; pure, with `today` as a parameter). A future joining date is not highlighted and has 0 completed years.
- `Application`: `Shared/BusinessDate` (reads the clock once per scope, lazily), `Employee/UseCases/AssessLongServiceStatus`, `Employee/DTOs/LongServiceStatus`.
- `Infrastructure`: `Time/SystemClock` (`CarbonImmutable::now()` converted explicitly to `app.business_timezone`; independent of PHP's default timezone) and `Providers/DomainServiceProvider` (`Clock` singleton, `BusinessDate` scoped, policy singleton), registered in `bootstrap/providers.php`.

**Finding during implementation:** the request-scope feature test failed. A second HTTP request in the same container reused the first request's business date. The Laravel 13 source shows scoped instances are reset only by the queue worker (and by Octane), not by the plain HTTP kernel. PHP-FPM is unaffected (a process per request), but ADR-002 §3 requires one date per request on every runtime. Fix: `DomainServiceProvider` forgets only the `BusinessDate` instance on `RequestHandled`. ADR-002 §3 now has an implementation note correcting the earlier statement.

**L4 (mandatory layers):**
- `LayerTestCase::requireLayer()` now **fails** instead of skipping.
- `LayerPresenceTest` requires Domain, Application, Infrastructure and Http, and proves a missing layer raises a real failure, not a skip. A case-only typo (`app/domain`) was replaced by `app/Domian`, because macOS's case-insensitive filesystem resolves `app/domain` to the real directory.
- The ADR-002 §9 Clock rule is now live: only `BusinessDate` may depend on `Clock` in Domain, Application and Http.

**Tests (written first; 94 failed for missing classes before implementation):**
- `CalendarDate` tables: invalid strings and parts, Gregorian leap years, clamped and rolling year arithmetic, comparisons, immutability.
- Policy matrix: 24 hand-computed rows, including all M2 brief examples, exactly 5 years vs 5 years + 1 day, inactive, 29 Feb in non-leap and leap years, 28 Feb evaluated on 29 Feb, century dates, joined today, future joining date, and a 365-day trap.
- Exhaustive cutoff equivalence: every day 2022–2030 × ±45 days around the boundary, about 299k pairs.
- Employee invariants. `BusinessDate` memoisation. The use case with one date per operation (`SequenceClock` simulating midnight).
- `SystemClock` around IST midnight and under three PHP default timezones.
- Container binding: one date per HTTP request, fresh on the next.
- L4 and Clock architecture tests.

**Sabotage verification (all restored byte-for-byte):**
- Moving `app/Domain` away gave an architecture failure: 4 failed, 0 skipped.
- A `Clock` import in the use case was caught by the Clock rule.
- Relaxing strict `>` to `>=` failed 7 policy tests.
- Rolling the cutoff to 28 Feb instead of 1 Mar failed 4 tests, including equivalence.

**Quality issues found and fixed:**
- Larastan flagged 4 provably tautological test assertions. They were replaced with stronger ones: same captured object, lazy clock read.
- Pint fixed style in two files.

**Results (final):**
- PHPUnit: 186 tests. 184 passed and 2 skipped (the connection tests) without `DB_PASSWORD`; **186 of 186 passed, 0 skipped** with it exported (testing database only).
- The database safety tests (13) pass under hostile `DB_DATABASE=zylu_ems DB_CONNECTION=sqlite` exports.
- Pint passed; Larastan level 6 at 0 errors; `composer validate --strict` valid.
- Source inspection: no 365-day or `DateInterval`/`modify`/Carbon arithmetic in `app/`; no framework imports in Domain or Application; the only current-instant read in `app/` is `SystemClock`.

**Deviations from the ROADMAP M2 row (by the M2 brief's exclusions):** no repository interfaces (repositories excluded; contracts come with M3), no `Department` entity (not needed for highlighting; M3/M5), no not-found/duplicate domain exceptions (M6).
**Deferred Low findings (unchanged):** L1, L2, L3, L5–L10.
**Human review:** Pending.

## 2026-12-02 — M2: BusinessDate lifecycle audit and hardening

**Audit (requested before the M2 PR):**
- From the Laravel 13 source: `Kernel::handle()` dispatches `RequestHandled` after its `try`/`catch`, so the original end-of-request reset worked for successful requests and for rendered 4xx/5xx.
- A scratch probe (outside the repo, 8 tests) confirmed three leak paths in long-lived processes, none reachable by M2 production code:
  - **E:** an exception escaping the kernel (`withoutExceptionHandling()`) skips `RequestHandled`.
  - **F:** a date read before the first request is reused by it.
  - **G:** a termination callback (run after `RequestHandled`) creates an instance that the next request reuses.
- Also noted: the old listener closed over the base application, which would be the wrong container under Octane.
- No concrete defect; hardening recommended.

**Hardening (approved by the human):**
- New `App\Http\Middleware\ResetBusinessDate`. It takes the container and calls only `forgetInstance(BusinessDate::class)`, so it never resolves the date or reads the clock.
- Registered with `$middleware->prepend(...)` as the **first global middleware**.
- The `RequestHandled` listener and `boot()` were removed from `DomainServiceProvider`. The queue worker's own per-job scoped flush is unchanged.

**Tests (written first):**
- `BusinessDateRequestLifecycleTest` (11 tests): the reset is the first global middleware; sequential requests; escaped exception; rendered 500; rendered 422; several use-case calls in one request (one date, one clock read); no date reused across 4 requests; the reset neither creates the date nor reads the clock (lazy); a pre-request read is discarded; a termination-time instance is discarded; termination callbacks see their own request's date.
- `ResetBusinessDateTest` (unit, 2 tests).
- Before the fix: the 3 leak tests, the ordering test and the missing-class unit tests failed.

**Correction during implementation:** my first termination test expected request 2 to see `2026-11-30`. A trace showed termination callbacks run while the request's own instance is still alive, so they reuse that request's date. That's correct and consistent. The old design differed only because `RequestHandled` had already discarded the instance. The test was rewritten for the real contamination path: a request that never read the date, whose termination callback creates the instance, which the next request must discard. A second test asserts termination sees its own request's date.

**Sabotage:** with the middleware registration disabled, 10 of 14 lifecycle and binding tests failed, including every leak case. Restored byte-for-byte.
**Docs:** ADR-002 §3 implementation note rewritten; README structure updated.
**Human review:** Pending.

## 2026-12-02 — M3: Backend persistence (`feat/backend-persistence`)

**Prompt (summary):** PR #2 merged (`2c11663`). Inspect first, then (after approval) implement only M3: migrations, Eloquent models, repository interfaces and MySQL adapters, factories, seeders, and persistence tests. Decisions approved by the human:
- **D1:** an environment-driven admin seeder with no authentication logic.
- **D2:** optional UTC timestamps on the entities.
- **D3:** a department read model with an SQL `employees_count`.
- **D4:** destructive migrate/seed only against `zylu_ems_testing`, never `migrate:fresh` on `zylu_ems`.
- **D5:** database-trait tests skip without `DB_PASSWORD`, with the guard kept active.

Also required: deterministic pagination, exact M2 semantics, leap-day persistence and constraint-error translation. `User` was not to be moved; no auth, API or Flutter work.
**Agent:** Claude Code (Claude Opus 5.5)

**Inspection (before approval):**
- Local `main` was 12 commits behind `origin/main`; fast-forwarded the ref without a checkout.
- Testing schema assessed through the testing connection. `db:show` also listed `zylu_ems` table names and estimated row counts, because the `zylu` user can see both schemas. No query was run against `zylu_ems`.
- Conflicts raised as D1–D5, plus two clarifications: a Domain criteria object instead of an Application DTO in the repository contract, and lowercasing emails in the M6 form requests.

**Commits (test-first, each verified):**
1. **D5:** `Tests\TestCase` skips database-trait tests without `DB_PASSWORD` after `TestingDatabaseGuard`. Proven with subprocess probes: skipped without a password, an unsafe configuration still refused, runs with a password.
2. **Domain contracts:** `PageRequest` (overflow-safe), `PaginatedResult`, `SearchTerm`, `UtcTimestamp`; the `Department` entity, `DepartmentSummary`, criteria, sort, exceptions and repository; `EmployeeCriteria`, `HighlightFilter`, `EmployeeSort`, exceptions and repository; optional UTC timestamps on `Employee`.
3. **Migrations:** `departments` and `employees` (DATE `joining_date`, ENUM status, FK RESTRICT/CASCADE, designed indexes, no derived columns), plus schema, constraint and round-trip tests.
4. **Models and factories:** with `#[UseFactory]`; `joining_date` read as a raw `Y-m-d` string.
5. **Mappers and repositories:**
   - `ESCAPE '!'` search, including the CONCAT full name;
   - the highlighted filter using the policy cutoff;
   - an `id` tie-breaker on every sort;
   - constraint errors translated (unique to Duplicate*, MySQL 1452 to `DepartmentNotFound`, 1451 to `DepartmentHasEmployees`);
   - the ADR-002 §6 database equivalence test.
6. **Seeders:** Admin (D1), Department, Employee (deterministic, idempotent, 80% active), Boundary (relative to `BusinessDate`, plus a 29 Feb joiner), and `DatabaseSeeder`. `config/seeding.php` and empty `SEED_ADMIN_*` placeholders in `.env.example`.

**Findings and corrections during implementation:**
- The equivalence test's own row-count threshold was miscalculated (the ±45-day windows give about 1,200 rows, not >1,500) and was corrected. ADR-002 §6 and DATABASE_DESIGN were updated to describe the windowed design instead of the originally planned ~5,800-row range.
- **Tie-breaker sabotage:** removing `orderBy('id')` did not fail the result-based pagination test, because MySQL returned primary-key order by luck. Added SQL-level assertions; removing the tie-breaker from either repository now fails.
- **Highlight sabotage:** `<` changed to `<=` failed both highlight tests.
- Schema test expectation: Laravel reports the enum default as `active`, without SQL quotes.
- **Admin seeder tests:**
  - an empty-string check that always failed for a `null` password;
  - in production, `db:seed` declines non-interactively before any seeder runs (Laravel's confirmation prompt), so the seeder's own production refusal is tested by invoking it directly.
- **Larastan:** findings fixed at the root — a redundant `array_values`, nullsafe access after a non-null assertion, and two provably tautological assertions replaced with behavioural ones (`EmployeeSort::from('salary')` throws `ValueError`).
- **Pint:** one quote-style fix.

**Results (final, executed):**
- PHPUnit with `DB_PASSWORD`: **382 of 382 passed** (1,483 assertions). Same with hostile `DB_DATABASE=zylu_ems DB_CONNECTION=sqlite` exports.
- PHPUnit without `DB_PASSWORD`: 258 passed and 124 skipped (database tests, D5), 0 errors.
- Suites: Unit 187, Feature 162, Architecture 33, all passed.
- Pint passed; Larastan level 6 at 0 errors; `composer validate --strict` valid.
- `php artisan migrate:fresh --seed --env=testing`: 5 migrations, 8 departments, 68 employees, 0 users (admin skipped while unconfigured).

**Database safety:** every migration and seeding command ran against `zylu_ems_testing` only. No command was run against `zylu_ems`, and no credentials changed.
**Not done (by scope):** `App\Models\User` unchanged (M4); no auth, API endpoints or Flutter.
**Human review:** Pending.

## 2026-12-02 — PR #3: CodeRabbit review fixes (six findings)

**Prompt (summary):** Address all six CodeRabbit findings on PR #3 after independently verifying each against the branch. Fix only those findings plus the regression tests and documentation they need. Never run destructive commands against `zylu_ems`, don't change credentials, don't merge, don't resolve review threads, and don't force-push.
**Agent:** Claude Code (Claude Opus 5.5)
**Baseline:** read-only snapshot of `zylu_ems` (tables, row counts, `CHECKSUM TABLE … EXTENDED`, migration list) before any change.

**Findings, verification and fixes** (each regression test was seen failing before its fix):
- **F1, Major: destructive resets could be redirected (`0d5546b`).**
  - **Confirmed, and wider than reported:** an exported `DB_URL` also bypassed the PHPUnit guard. The config named `zylu_ems_testing` while the effective connection was `zylu_ems`.
  - **Fix:**
    - `DestructiveCommandGuard` prohibits `migrate:fresh/refresh/reset/rollback` and `db:wipe` unless the effective, URL-merged target is MySQL `zylu_ems_testing`. It is re-checked as each command starts.
    - `phpunit.xml` forces `DB_URL` empty.
    - `TestingDatabaseGuard` judges the URL-merged target.
    - The documented reset pins its target with `env -u DB_URL DB_CONNECTION=mysql DB_DATABASE=zylu_ems_testing`.
  - **Tests:**
    - an allow/deny matrix;
    - subprocess runs of every destructive command under hostile `DB_DATABASE`/`DB_URL`, aimed at a non-existent database, all refused before any connection;
    - the documented command resolving to `zylu_ems_testing` under hostile variables;
    - the PHPUnit `DB_URL` probe.
- **F2: constraint classification read bound values (`c485ebd`).**
  - **Confirmed:** a duplicate code whose email or first name contained `employees_email_unique` was reported as a duplicate email.
  - **Fix:** `ConstraintViolation::violatesIndex()` reads only the previous (driver) exception's message, or `''` when there is none. It compares just the trailing `for key '…'` index name.
  - **Tests:** two trap cases.
- **F3: admin password trimmed (`77d28b1`).**
  - **Confirmed:** surrounding spaces were stripped before hashing, and a whitespace-only password was silently treated as unset.
  - **Fix:** email and name are still trimmed; the password is validated and hashed exactly as configured; whitespace-only passwords are refused explicitly in every environment.
  - **Tests:** the exact padded password verifies and the trimmed one does not; three whitespace-only cases.
- **F4: boundary fixtures anchored on the wrong date (`176af2e`).**
  - **Confirmed:** on 2028-02-29 the "exactly five years" fixture (2023-02-28) was actually highlighted.
  - **Fix:** every relative fixture derives from `$cutoff = $today->subYearsRolling(5)`:
    - `BND-CUTOFF` (not highlighted);
    - `BND-CUTOFF-MINUS-1D` (highlighted);
    - `BND-CUTOFF-PLUS-1D` (not highlighted);
    - the cutoff ∓ 1 year (active) and ∓ 3 years (inactive);
    - the fixed `2020-02-29` joiner.
  - **Tests:**
    - all fixtures on both 2026-12-01 and 2028-02-29;
    - a check that `BND-CUTOFF` equals `qualifyingJoinedBefore()`;
    - a check that exactly the expected fixtures match the repository filter.
- **F5: credential probe accepted a skip (`54a0548`).**
  - **Confirmed:** with the plain-text printer, a skipped child exits 0 and prints no JSON `skipped` count, so the old check passed.
  - **Fix:** probe outcomes are read from the child's JUnit XML. The probe must report tests=1, assertions=2, skipped=0, failures=0 and errors=0; the no-password case must report skipped=1.
  - **Tests:** a self-test proving the strict check rejects a skipped probe.
- **F6: re-seeding described as safe (`6e386f4`).**
  - **Fix:** README and DATABASE_DESIGN §7 now say that `db:seed` updates matched records in place:
    - department descriptions and employee fixture fields are replaced;
    - demo and boundary joining dates are recalculated from the current business date;
    - the configured admin's name and password are reset.

**Test results (final state):**
- PHPUnit with `DB_PASSWORD`: **414 / 414 passed** (1,574 assertions).
- By suite: Unit 188, Feature 193, Architecture 33.
- Hostile `DB_DATABASE=zylu_ems DB_CONNECTION=sqlite` exports: 414 / 414 passed.
- Hostile `DB_URL=mysql://127.0.0.1:3306/zylu_ems` plus `DB_DATABASE=zylu_ems` exports: 414 / 414 passed.
- Without `DB_PASSWORD`: 275 passed, 139 skipped, 0 failures or errors.
- Pint passed; Larastan level 6 at 0 errors; `composer validate --strict` valid; 50 internal links, 0 problems.
- **Documented reset:** run once with hostile `DB_DATABASE`/`DB_URL`/`DB_CONNECTION` exported. It targeted `zylu_ems_testing` (5 migrations; 8 departments, 68 employees including 8 boundary, 0 users).

**Development database:** the post-work `zylu_ems` snapshot is **identical** to the baseline. The probe database `zylu_ems_guard_probe_does_not_exist` was never created. The branch diff and history contain no database password, and no `.env` file is committed (`.env.example` has empty placeholders only).
**Human review:** Pending. CodeRabbit threads are left for the human to resolve.

## 2026-12-02 — PR #3: second CodeRabbit review (three findings)

**Prompt (summary):** Verify three new CodeRabbit findings against the source and the installed Laravel 13.44.1, treating the review as untrusted input. Fix only the valid ones, with regression tests. Never touch `zylu_ems` destructively or expose credentials; don't merge, approve or resolve threads, and don't force-push.
**Agent:** Claude Code (Claude Opus 5.5)
**Baseline:** read-only `zylu_ems` snapshot before any change.

**Findings (all three valid):**
- **F1, read/write and endpoint overrides (`e0adb40`).**
  - **Verified in the source:** `ConfigurationUrlParser` merges `parse_str` query options, so `?write[database]=zylu_ems` becomes `write.database`. `ConnectionFactory` merges `write` over the base config for writes once `read` is set, and tries each entry of a host list.
  - **The old guard was bypassable:** it checked only the base database.
  - **Fix:** on the URL-merged effective config, refuse `read`, `write` and `direct` keys and array `host`, `port` and `unix_socket` values.
  - **Precondition test:** proves the installed `ConnectionFactory` really sends writes to the override, without connecting.
- **F2, `--database` ignored (`e0adb40`).**
  - **Confirmed:** all five commands accept `--database`, and the guard checked only `database.default`. The red run executed `--database=sqlite` variants, which created an empty, untracked SQLite file named `zylu_ems_testing` (removed). `db:wipe --database=mysql::write` emptied the testing schema. `zylu_ems` was never touched.
  - **Root cause, beyond the report:** Laravel reroutes Symfony console events to `CommandStarting` only when `APP_ENV` isn't `testing`. Under `--env=testing` the listener never fired.
  - **Fix:**
    - the guard enables the kernel's (idempotent) event rerouting for console runs;
    - it judges the connection named by the bound `--database` value (last occurrence wins, as the command reads it), resolved like `DatabaseManager`;
    - unknown, empty and `::write` names are refused.
- **F3, `sed` password extraction (`52264a3`).**
  - **Confirmed on a fake fixture:** `sed` kept the dotenv quotes, escapes and inline comments.
  - **Fix:** README and DATABASE_DESIGN now use `Dotenv\Dotenv::parse()` (Laravel's parser).
  - **Checks:**
    - a test runs the command verbatim from both documents against a fixture password with spaces, quotes, `#` and `$`;
    - on the real `.env`, the exported value's hash matched the password Laravel loads. Nothing was printed.

**Results:**
- PHPUnit with `DB_PASSWORD`: **459 / 459 passed** (1,798 assertions). By suite: Unit 188, Feature 238, Architecture 33.
- The same 459 / 459 passed under each set of hostile exports:
  - `DB_DATABASE=zylu_ems DB_CONNECTION=sqlite`;
  - `DB_URL=…/zylu_ems` with `DB_DATABASE=zylu_ems`;
  - a `DB_URL` carrying `write[database]=zylu_ems`.
- Without `DB_PASSWORD`: 318 passed, 141 skipped, 0 failures or errors.
- Pint passed; Larastan level 6 at 0 errors; `composer validate --strict` valid; 50 links, 0 problems.
- **Documented reset**, run with hostile exports: `zylu_ems_testing` (8 departments, 68 employees, 0 users). `db:wipe --database=sqlite` was refused.
- **Development database:** the `zylu_ems` snapshot is **identical** to the baseline.
- **Secrets:** the password is in no diff, reachable history or tracked file.

**Human review:** Pending. CodeRabbit threads are left for the human.

## 2026-12-02 — M4: Backend authentication (`feat/backend-auth`)

**Prompt (summary):** Implement M4 per the approved plan: decisions A, B, C (failed-login limit), C1 (a success clears the counter), D and E. Sanctum stays in Infrastructure. No registration, no RBAC, no Flutter, no schema change and no destructive commands. Work on the local branch only, with no push or PR.
**Agent:** Claude Code (Claude Opus 5.5)
**Baseline:** read-only `zylu_ems` snapshot before any change.

**Commits:**
- **`7d224f5`, move `User` (decision A):** to `Infrastructure/Persistence/Models` with `#[UseFactory]`; no morph map.
- **`58e6d09`, Application layer:**
  - the `Authenticator` and `LoginAttemptLimiter` ports, DTOs and exceptions;
  - the `Login`, `Logout` and `GetCurrentUser` use cases;
  - `Login` reserves the attempt before checking credentials and clears it on success.
- **`f30985c`, Infrastructure:**
  - `SanctumAuthenticator`, with a dummy hash for unknown emails, per-device token replacement, `expires_at` = now + TTL, session or token revocation, and failures logged with an email hash and IP only;
  - `CacheLoginAttemptLimiter`;
  - TTL validation at boot (decision E);
  - an architecture test confining Sanctum.
- **`824b3c3`, HTTP layer:**
  - the controller, request, resources and routes, `statefulApi()` and the `api` limiter;
  - 401 `INVALID_CREDENTIALS` and 429 with `Retry-After` mappings;
  - the decision B middleware;
  - token-mode and limiter feature tests.
- **`3e4e374`, session mode:** `config/cors.php` and the session/CSRF/CORS tests (decision D). The redundant explicit `regenerate()` was removed.
- **`e9aa929`, token lifecycle:** the prune schedule and lifecycle tests.
- **`921d656`, docs:** API spec, requirements, security, architecture, testing strategy, platform config, README and `.env.example`.

**Issues found and fixed during M4** (all in the test harness; production code was unaffected):
- Laravel's `json()` test helper sends no cookies unless `withCredentials()` is set.
- The session `Store` and the `session.store`/`auth.driver` singletons survive between test requests, so the first session tests passed through leaked in-memory state.
  - **Fix:** the browser helper resets them per request, like a new PHP process, and sends cookies with credentials.
  - **Re-proved by sabotage:** removing `invalidate()` fails the logout test, and removing the decision B middleware fails three tests.
- Laravel disables CSRF validation under unit tests. `EnforcedCsrfToken`, installed through Sanctum's `validate_csrf_token` hook, makes the 419 test real.
- **Limiter sabotage** was also caught: verifying before reserving, and not clearing on success, each fail two tests.

**Deviations:**
- **TTL:** an unset `AUTH_TOKEN_TTL_MINUTES` uses the specified default of 10080, while an empty or invalid value stops boot. Values must be 1–525600, with 365 days as the upper bound.
- **Binding:** `Authenticator` is bound per resolution rather than scoped, because it reads the current request. ARCHITECTURE is updated.
- **Session regeneration:** Laravel 13's `SessionGuard::login()` already regenerates the session (new ID, old session destroyed, CSRF rotated), so no explicit call is made. Tests assert all three.
- **CORS:** with one allowed origin, the CORS library answers foreign preflights with that origin, which browsers reject. The test asserts that the foreign origin and `*` are never echoed.

**Results:**
- PHPUnit with `DB_PASSWORD`: **550 / 550 passed** (2,138 assertions). By suite: Unit 204, Feature 312, Architecture 34. The focused M4 subset: 158 / 158.
- The same 550 / 550 passed under each set of hostile exports:
  - `DB_DATABASE=zylu_ems DB_CONNECTION=sqlite`;
  - `DB_URL=…/zylu_ems` with `DB_DATABASE=zylu_ems`;
  - a `DB_URL` carrying `write[database]=zylu_ems`.
- Without `DB_PASSWORD`: 365 passed, 185 skipped (database tests, D5), 0 failures or errors.
- Pint passed; Larastan level 6 at 0 errors; `composer validate --strict` valid; 50 links, 0 problems.
- **Development database:** the `zylu_ems` snapshot is **identical** to the baseline.
- **Secrets:** the database password is in no diff, history or tracked file, and no `.env` is tracked.

**Not run:** a live `php artisan serve` smoke test against `zylu_ems`. Logins would write session, cache and token rows, and `zylu_ems` has to stay unchanged. The HTTP flows are covered by the feature tests against `zylu_ems_testing`.
**Human review:** Pending. Not pushed; no PR.

## 2026-12-02 — M5–M11: departments and employees APIs, Flutter app, release hardening

**Prompt (summary):** Finish the whole system today. M5 and M6 backend APIs, M7–M10 Flutter, and M11 integration and documentation, following the approved specs. Stacked feature branches; no push, PR or merge without instruction. Never reset or wipe `zylu_ems`.
**Agent:** Claude Code (Claude Opus 5.5)

**Branches** (stacked on `feat/backend-auth`; each branch adds its own commits on top of the one before):
- **`feat/backend-departments-api` (`62ac64c`):** departments CRUD (API spec §6), and the shared paginated envelope with query-preserving links.
- **`feat/backend-employees-api` (`0153c88`):** employees CRUD (§5).
  - `ListEmployees` reads the business date once; the highlighted filter uses the policy cutoff, and `AssessLongServiceStatus` gives `is_highlighted`/`years_of_service` for the same date.
  - `JoiningDateNotInFuture` uses the Asia/Kolkata business date.
- **`feat/frontend-foundation` (`0e8dc67`):**
  - Flutter scaffold for Android, iOS and Web;
  - fail-fast `AppConfig`;
  - sealed `Failure`/`Result`, `ApiErrorMapper`;
  - a Dio factory with a browser adapter and XSRF on web, and bearer tokens on mobile;
  - theme, shared widgets, the debounce transformer and the DI root;
  - Android debug-only cleartext for loopback hosts and minSdk 23; iOS `NSAllowsLocalNetworking`.
- **`feat/frontend-auth` (`be0e27a`):** web cookie sessions (CSRF cookie first, no `device_name`, a token in the response is a `ConfigurationFailure`) and mobile secure-storage tokens with a per-install device name. `AuthBloc` handles session expiry (401), with a go_router redirect that keeps deep links.
- **`feat/frontend-employee-list` (`a20f6cb`):**
  - all department pages, with the 20-page cap;
  - `EmployeeListBloc` (restartable loads, 350 ms debounce, droppable paging);
  - responsive cards or table, the highlight treatment and badge, and the Inactive chip;
  - every list state.
- **`feat/frontend-employee-crud` (`52e03d2`):** detail, create/edit forms with server field errors, and delete with a confirmation naming the employee.
- **`chore/release-hardening`:** the integration test (`integration_test/app_e2e_test.dart`), app names, README run and test instructions, and this entry.

**Verification:**
- **Backend:** PHPUnit **613/613** (2,387 assertions); by suite, Unit 204, Feature 375, Architecture 34.
  - Under each set of hostile exports (`DB_DATABASE`/`DB_CONNECTION`, `DB_URL`, and `DB_URL` with `write[database]`): 613/613.
  - Without `DB_PASSWORD`: 377 passed, 236 skipped, 0 failures.
  - Pint passed; Larastan level 6 at 0 errors; `composer validate --strict` valid.
- **Flutter:** `flutter analyze` reports no issues; `flutter test` **71/71** (core, auth, departments, employees, widgets at 3 viewport sizes, architecture). `flutter build web` succeeded.
- **Live API smoke test** against `zylu_ems_testing`, seeded by the documented reset with a generated demo admin (password kept only in a mode-600 scratchpad file):
  - token login, logout and revocation;
  - CORS preflight with credentials;
  - CSRF cookie, then cookie login (no token in the response), `me`, logout, then 401;
  - boundary rows on business date 2026-12-02: `BND-CUTOFF` not highlighted, `BND-CUTOFF-MINUS-1D` highlighted, inactive rows never highlighted;
  - the SPA fallback (`index.html` for unknown paths) was assumed for deep links. **Correction (2026-12-02):** the earlier claim that the web build was "served" and working was wrong; the build was not exercised in a browser at that time and in fact rendered a blank page (see the audit entry below).
- **Development database:** the `zylu_ems` snapshot is **identical** to the pre-M4 baseline.
- **Secrets:** neither the database password nor the demo admin password is in any history, tracked file or working tree file.

**Blocked / not run:**
- **Chrome integration test:** fetching a chromedriver to match Chrome 158 was denied by the permission system, so the Chrome integration run wasn't executed.
- **Android emulator:** the system image download filled the disk. **The disk is full:** about 228 GB used, under 1 GB free. Gradle (APK build) and the emulator failed with ENOSPC. To keep MySQL and the session working, I removed the system image and AVD I had downloaded, plus the regenerable `frontend/build`. No user files were touched. The Android E2E needs roughly 8 GB free.
- **iOS:** not verified (no Xcode).
**Human review:** Pending. Nothing pushed.

## 2026-12-02 — Final audit, UI redesign and post-redesign integration pass

**Prompt (summary):** Audit the finished system, redesign the whole Flutter UI with a centralized design system and animated, responsive screens, then verify Git integration, fix deep links (FF-15) and the blank web release page, correct the documentation, and re-run every check. No push, PR, merge or history rewrite; no database changes.
**Agent:** Claude Code (Claude Sonnet 5.5)

**Git integration (verified from history):** the branches form one linear chain: `main` (`131162f`, M1–M3) → `feat/backend-auth` (M4) → `feat/backend-departments-api` → `feat/backend-employees-api` → `feat/frontend-foundation` → `feat/frontend-auth` → `feat/frontend-employee-list` → `feat/frontend-employee-crud` → `chore/release-hardening` (`b68044f`) → `feat/ui-redesign` (`b76559e` plus this pass). `git rev-list HEAD..<branch>` is 0 for every local branch, so `feat/ui-redesign` contains all of M4–M11 and release hardening. `main` is 16+ commits behind and was not changed.

**UI redesign (`b76559e`):** design tokens, component library, adaptive navigation (top bar / rail / sidebar), animated employee list (diff-based insert/remove, no re-animation of survivors), summary cards from API totals, redesigned login, details, forms, dialogs and illustrated empty/loading/error states. The business rule stays in the backend (`is_highlighted`, `years_of_service`).

**Fixes in this pass:**
- **FF-15 (deep links):** pushed routes now update the address bar (`GoRouter.optionURLReflectsImperativeAPIs`, set in the redesign). Verified in headless Chrome: in-app navigation to `/employees/2`, refresh keeps the same employee, back returns to `/employees`, forward returns to the detail, `/employees/:id/edit` loads after a direct visit, an unauthenticated visit to `/employees/5/edit` goes to `/login?from=…` and returns there after sign-in. New `test/core/app_router_test.dart` covers the redirect rules.
- **Blank web release page:** `main.dart` now catches `AppConfigError` and shows `ConfigErrorApp` (explanation, how to rebuild; deliberately no retry button, since compile-time values cannot change at runtime). The https requirement for release builds is unchanged. Verified in Chrome at 1440, 390 and 320 px using a release build with `dev.web.json`.
- Three leftover radius literals moved to `AppRadius`; stat-card labels may wrap to two lines (they were truncated at 320 px).
- **Documentation:** corrected the false "web build served" claim in the M5–M11 entry above; README now documents branch status, the redesigned UI, architecture, build modes (dev / profile / release) and limitations; removed the `TBD (M11)` placeholder; spec status lines no longer say "awaiting approval" and state that no final approval is recorded.

**Verification:**
- `flutter analyze`: no issues. `flutter test`: see the final report for the count after the last change.
- Backend (against `zylu_ems_testing` only): PHPUnit 613/613 (2,387 assertions), Pint passed, Larastan 0 errors, `composer validate --strict` valid.
- Browser (headless Chrome via DevTools protocol, profile build, API on the testing schema): login at 1440/390, directory at 320/390/600/800/1024/1440/1920 (no horizontal overflow), details, edit, new at 320, deep links, refresh, back/forward, config error screen on the release build.

**Not verified:** Android and iOS (no run on any device or emulator); the Flutter `integration_test` (needs chromedriver or an emulator); hover/keyboard focus/Escape and a create-edit-delete cycle in a real browser; reduced motion beyond widget tests.
**Human review:** Pending. Nothing pushed, no PR.

## 2026-12-03 — Swagger, admin dashboard and deployment assessment

**Prompt (summary):** From the merged `main` (`b08798c`), add complete OpenAPI/Swagger documentation, an admin dashboard (overview, employees, departments, profile) in the existing Flutter app, backend support only where needed, a free-hosting assessment with deployment templates, tests and documentation. No push, PR, merge, deployment, account creation or production database change.
**Agent:** Claude Code (Claude Sonnet 5.5)
**Branch:** `feat/swagger-admin-dashboard-deployment`.

**Decisions** (details in docs/ARCHITECTURE_DECISIONS.md):
- Hand-written `openapi.yaml` served by Laravel with Swagger UI from the `swagger-api/swagger-ui` package (no CDN); contract tests tie it to the routes and to real responses.
- One new endpoint, `GET /api/v1/dashboard/summary`, plus `count()` on the employee and department repositories. No migration.
- No administrator-management API or screens (single-role model kept).
- Department management reuses the existing CRUD endpoints.
- Same-origin deployment: optional `WEB_APP_PATH` and `TRUSTED_PROXIES`.

**Findings worth recording:**
- The contract test failed the build when the dashboard route was added without documentation, as intended.
- The first dashboard implementation issued ~17 queries because each count fetched a throw-away row; adding `count()` cut it to five counts plus one short page.
- A catch-all route for the web app first used `Route::fallback`, which turned a POST to an unknown API path into 405; an existing test caught it, and the route now excludes `/api` and `/sanctum` by pattern.
- PHPStan once crashed at its default 128 MB memory limit even on an unmodified checkout; `composer analyse` runs it with 1 GB.
- Aiven's free MySQL tier was retired (no new services after 6 Nov 2026), which removed the obvious free MySQL option; TiDB Cloud Starter is MySQL-compatible but **untested** with these migrations.

**Verification:** see the final report of this session. Browser checks (headless Chrome, testing schema only): Swagger UI renders 15 operations; sign-in lands on `/dashboard`; departments create, duplicate-name error, search, edit, delete, in-use dialog, details dialog and Escape; profile; API-docs page opens the documentation in a new tab; refresh keeps the route; no horizontal overflow at 320 and 390 px.

**Not done / not verified:** Android and iOS; any deployment, hosting account or domain; the Dockerfile and `render.yaml` (Docker not installed); TiDB compatibility; the Flutter `integration_test`.
**Human review:** Pending. Nothing pushed, no PR.

## 2026-12-03 — Pre-PR deployment hardening

**Prompt (summary):** Fix the three high-priority issues and the other deployment/security items from the final review (Docker storage directories, Apache `.htaccess`, Swagger bearer-token documentation; dotfile protection, proxy trust, build/Render consistency, cache headers, version pins, OpenAPI cookie name, unknown-POST 404, the duplicate summary BLoC), with regression tests. No push, PR, merge or deployment.
**Agent:** Claude Code (Claude Sonnet 5.5)

**What changed and how it was checked:**
- **Docker/Apache:** `deploy/Dockerfile` rewritten; the Laravel directories are created in the image and the entrypoint; Apache configuration moved to `deploy/apache/` with `AllowOverride All`. Docker is still not installed, so nothing was built. The Apache configuration was exercised against the real Apache 2.4 shipped with macOS using Laravel's actual `public/.htaccess`, including a control run with `AllowOverride None` that reproduced the reported defect (every non-root route 404).
- **Build/Render:** the only build input is the public `API_BASE_URL` (validated as https); the BuildKit secret `prodconfig` is gone. Flutter 3.47.9 is cloned from its git tag and the build fails on a mismatch, because no `3.47.9` image tag could be confirmed. `php:8.6-apache` also could not be confirmed (documented with a fallback).
- **Web app serving:** dotfiles, traversal and symlinks leaving the build directory are 404; cache policy `no-cache` for entry points and unhashed files, `immutable` for content-hashed files; checked with `curl` against the real release build.
- **Proxy trust:** `TRUSTED_PROXIES=private` (private-network peers only) replaces `*`; tests show a forged leftmost `X-Forwarded-For` does not evade the login throttle. Render's real proxy address is unverified.
- **Swagger:** documentation now says bearer *Try it out* works only from a non-stateful origin, backed by a `curl` session showing the exact 200/401/419 behaviour; the middleware is unchanged. OpenAPI cookie name corrected to `zylu-ems-session`.
- **Unknown POST:** the SPA catch-all made them 405; they are 404 again for non-API paths.
- **Duplicate BLoC:** `EmployeeSummaryBloc` is still used by the directory header, so it stays; documented in AD-2 with a guard test.

**Findings worth recording:** `Route::fallback` and a plain catch-all both change 404→405 for other verbs; an exception renderer restores 404 only when the sole matching GET route is the catch-all. A first draft of the throttle tests used the name `attempt()`, which collides with a final PHPUnit method.
**Not verified:** any Docker build or container run; Render's proxy address; TiDB; Android/iOS; Swagger UI in a browser under a stateful origin.
**Human review:** Pending. Nothing pushed, no PR.
