# Database Design

| | |
|---|---|
| Status | Draft. Updated for Phase 1 review clarifications C5, C7 and technical review TR1, TR2, TR5 (2026-12-01). Implemented through M11 and the UI redesign on the local branch chain; no formal final approval is recorded in this repository, so the status stays Draft pending human review (2026-12-02). |
| Engine | MySQL (local server 26.10.0 verified running), InnoDB, `utf8mb4` / `utf8mb4_0900_ai_ci` |
| Related | [ADR-004](adr/ADR-004-database-design.md) · [ADR-002](adr/ADR-002-employee-highlighting-rule.md) |

## 1. Entity-relationship diagram

```mermaid
erDiagram
    DEPARTMENTS ||--o{ EMPLOYEES : "has (ON DELETE RESTRICT)"
    USERS ||--o{ PERSONAL_ACCESS_TOKENS : "owns (polymorphic tokenable)"
    USERS ||--o{ SESSIONS : "has (web)"

    DEPARTMENTS {
        bigint_unsigned id PK
        varchar_100 name UK
        text description "nullable"
        timestamp created_at
        timestamp updated_at
    }
    EMPLOYEES {
        bigint_unsigned id PK
        varchar_20 employee_code UK
        varchar_100 first_name
        varchar_100 last_name
        varchar_255 email UK
        varchar_20 phone "nullable"
        varchar_100 designation
        bigint_unsigned department_id FK
        date joining_date
        enum status "active|inactive"
        timestamp created_at
        timestamp updated_at
    }
    USERS {
        bigint_unsigned id PK
        varchar name
        varchar email UK
        varchar password "bcrypt hash"
        varchar remember_token "nullable"
        timestamp created_at
        timestamp updated_at
    }
```

## 2. Tables

### 2.1 `departments`

| Column | Type | Null | Default | Constraint / note |
|---|---|---|---|---|
| `id` | BIGINT UNSIGNED AUTO_INCREMENT | no | | PK |
| `name` | VARCHAR(100) | no | | **UNIQUE** `departments_name_unique` (the ci collation makes it case-insensitive) |
| `description` | TEXT | yes | NULL | |
| `created_at` | TIMESTAMP | yes | | UTC |
| `updated_at` | TIMESTAMP | yes | | UTC |

### 2.2 `employees`

| Column | Type | Null | Default | Constraint / note |
|---|---|---|---|---|
| `id` | BIGINT UNSIGNED AUTO_INCREMENT | no | | PK |
| `employee_code` | VARCHAR(20) | no | | **UNIQUE** `employees_employee_code_unique` |
| `first_name` | VARCHAR(100) | no | | |
| `last_name` | VARCHAR(100) | no | | |
| `email` | VARCHAR(255) | no | | **UNIQUE** `employees_email_unique`. Stored lowercase. |
| `phone` | VARCHAR(20) | yes | NULL | Stored as entered (validated format) |
| `designation` | VARCHAR(100) | no | | Free text (see §6) |
| `department_id` | BIGINT UNSIGNED | no | | **FK** → `departments.id` **ON DELETE RESTRICT ON UPDATE CASCADE** |
| `joining_date` | **DATE** | no | | Date-only (BR-6). No timezone conversion possible. |
| `status` | ENUM('active','inactive') | no | `'active'` | Strict SQL mode rejects other values |
| `created_at` | TIMESTAMP | yes | | UTC |
| `updated_at` | TIMESTAMP | yes | | UTC |

**Deliberately absent:** `years_of_service`, `is_highlighted`, `experience` (BR-7). They are derived per request from `joining_date`, `status` and the injected clock.

### 2.3 Authentication and framework tables

| Table | Needed? | Why |
|---|---|---|
| `users` | **Yes** | Administrator accounts (Laravel default schema; `email_verified_at` kept as a nullable default column) |
| `personal_access_tokens` | **Yes** | Sanctum bearer tokens for mobile (token hash, abilities, `last_used_at`, `expires_at`) |
| `sessions` | **Yes** | `SESSION_DRIVER=database` for the Web SPA cookie session (ADR-003) |
| `cache`, `cache_locks` | **Yes** | `CACHE_STORE=database` backs the rate limiter without needing Redis |
| `password_reset_tokens` | No | No password reset flow (non-goal). Removed from the skeleton migration. |
| `jobs`, `job_batches`, `failed_jobs` | No | No queued work. Removed from the skeleton (`QUEUE_CONNECTION=sync`). |

Removing unused skeleton tables keeps the schema honest. The removal is recorded in the M1 PR.

## 3. Indexes

| Index | Columns | Serves |
|---|---|---|
| PK | `employees.id` | Lookups, tiebreaker sort |
| UNIQUE | `employees.employee_code` | Integrity, search by code (prefix part) |
| UNIQUE | `employees.email` | Integrity, search by email (prefix part) |
| FK index | `employees.department_id` | Department filter, FK checks, `employees_count` |
| `employees_status_joining_date_index` | `(status, joining_date)` | `highlighted=true` (`status='active' AND joining_date < ?`) and the status filter |
| `employees_joining_date_index` | `(joining_date)` | `sort=joining_date` without a status filter |
| `employees_last_name_first_name_index` | `(last_name, first_name)` | Default `sort=name` |
| UNIQUE | `departments.name` | Integrity, sort by name |

*Contains* search (`LIKE '%term%'` on `first_name`, `last_name`, `CONCAT(first_name, ' ', last_name)`, `email` and `employee_code`) cannot use B-tree indexes. That is acceptable at assessment scale (NFR-04 target: 10k rows). A FULLTEXT index is the documented upgrade path (see Risks).

**Search and collation.** All searchable columns use `utf8mb4_0900_ai_ci`, so `LIKE` matching is case- and accent-insensitive. `CONCAT` of two columns with the same collation keeps that collation. User input is escaped with an explicit `ESCAPE '!'` clause (`!`, `%`, `_` escaped) rather than MySQL's default backslash, which behaves differently under `NO_BACKSLASH_ESCAPES` (API_SPECIFICATION §5.2.1).

## 4. Referential behaviour

| Action | Behaviour | Enforced by |
|---|---|---|
| Delete an employee | **Hard delete** of the row. Nothing references `employees`, so there is no cascade. | `DELETE` statement |
| Delete a department with employees | **Refused.** The API returns `409 DEPARTMENT_HAS_EMPLOYEES`. | Use case check (friendly error) **and** FK `ON DELETE RESTRICT` (backstop) |
| Delete an empty department | Allowed | — |
| Change `departments.id` | Cascades to `employees.department_id` (never done by the app; defensive) | FK `ON UPDATE CASCADE` |
| Insert or update an employee with an unknown department | Refused (`422` from validation; FK error as backstop) | Form Request `exists` + FK |
| Duplicate email or code | Refused (`422` from validation; unique violation mapped to `409` on a race) | Form Request `unique` + UNIQUE index |

`ON DELETE CASCADE` was rejected because deleting a department would silently erase employee records. `SET NULL` was rejected because every employee must have a department (A4).

## 5. Migrations

Order, each with a working `down()`:

1. `0001_01_01_000000_create_users_table` (skeleton, trimmed of `password_reset_tokens`; keeps `sessions`)
2. `0001_01_01_000001_create_cache_table` (skeleton)
3. `…_create_personal_access_tokens_table` (Sanctum `install:api`)
4. `…_create_departments_table`
5. `…_create_employees_table` (FK to departments, so it is created after them and dropped before them)

Rules:
- Every migration must pass `migrate` → `migrate:rollback` → `migrate` in CI (a migration round-trip test).
- No data changes inside schema migrations.
- Schema changes after merge get a new migration. Merged migrations are never edited.

## 6. Normalisation notes

- **3NF**: department attributes live only in `departments`. Employee rows reference them by key.
- `designation` stays free text. There is no requirement to manage designations, and a lookup table would be premature (it can be extracted later without breaking the API).
- `full_name` is not stored. It is composed in the Resource.

## 7. Seed data

`DatabaseSeeder` runs:

| Seeder | Content |
|---|---|
| `AdminUserSeeder` | One administrator from `SEED_ADMIN_NAME`, `SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD`, read through `config/seeding.php` (no default email or password). **Implemented in M3:** skipped when unconfigured outside production; **refused** when unconfigured in production; half-configuration, invalid emails, whitespace-only passwords and weak or default passwords (fewer than 12 characters, common words, equal to the email) are refused in every environment. Email and name are trimmed; the password is never trimmed, and the exact configured value is validated and stored as a bcrypt hash. Never printed. |
| `DepartmentSeeder` | 8 departments: Engineering, Product, Design, Sales, Marketing, Human Resources, Finance, Operations (with descriptions). |
| `EmployeeSeeder` | ~60 realistic employees from factories, distributed across departments, ~80% active. Joining dates are spread over 0–12 years. |
| `BoundaryEmployeeSeeder` | Demo boundary cases recomputed from the **business date** (via the `Clock`) on every run, all derived from the highlight cutoff `today.subYearsRolling(5)` (ADR-002 §4): `BND-CUTOFF` joins **on** the cutoff (not highlighted), `BND-CUTOFF-MINUS-1D` the day before (highlighted) and `BND-CUTOFF-PLUS-1D` the day after (not highlighted). It also seeds the cutoff ∓ 1 year (active: highlighted / not), the cutoff ∓ 3 years (inactive, never highlighted) and a fixed 29 February joiner (`2020-02-29`). The cutoff is not always the exact fifth anniversary: on 2028-02-29 it is 2023-03-01, so 2023-02-28 is already highlighted. |

Factories (`DepartmentModelFactory`, `EmployeeModelFactory`) are also used by tests with explicit dates.

**What re-seeding overwrites (PR #3 review, Finding 6).** Every seeder upserts by a natural key, so repeating `db:seed` never duplicates rows. It is **not additive or harmless**, though: each matched record is **updated in place**, and manual edits to it are lost.
- **Departments** (by name): descriptions are reset to the seeded text.
- **`ZYL-0001`–`ZYL-0060`** (by code): all fixture fields are replaced, and joining dates are recomputed as offsets from the current business date.
- **`BND-*`** (by code): all fields are replaced, and joining dates are recalculated from the current business date's cutoff.
- **Administrator** (by `SEED_ADMIN_EMAIL`): name and password are reset to the configured values.

Unrelated rows are untouched.

**Seeding commands (M3 decision D4; PR #3 review, Finding 1).** Destructive commands run **only** against the testing schema. The documented reset pins its target explicitly, so an inherited `DB_URL` or `DB_DATABASE` cannot redirect it:

```bash
cd backend
export DB_PASSWORD="$(php -r 'require "vendor/autoload.php"; echo Dotenv\Dotenv::parse(file_get_contents(".env"))["DB_PASSWORD"] ?? "";')"
env -u DB_URL DB_CONNECTION=mysql DB_DATABASE=zylu_ems_testing \
    php artisan migrate:fresh --seed --env=testing --force
```

`.env.testing` is committed and holds no password, and `--env=testing` loads only that file, so the password is exported from your ignored `backend/.env`. The command parses it with phpdotenv, the same parser Laravel uses. Surrounding quotes and inline comments are removed, and spaces, quotes, `#` and `$` inside the value are kept. The value is captured into the variable and never printed. A variable already in the environment takes precedence over `.env.testing`. (A password ending in a newline is not supported: shell command substitution strips trailing newlines.)

Two further layers enforce this whatever command is typed:
- **Artisan guard.** `App\Infrastructure\Database\DestructiveCommandGuard` prohibits `migrate:fresh`, `migrate:refresh`, `migrate:reset`, `migrate:rollback` and `db:wipe` unless the **effective** target is MySQL `zylu_ems_testing`.
  - **Connection:** it judges the connection the command will actually use: the `--database` option if given (an unknown, empty or `::write`-style name is refused), otherwise `DB_CONNECTION`.
  - **Effective config:** that connection's config with `DB_URL` merged in exactly as Laravel connects.
  - **Single write endpoint:** read/write splits (`read`/`write`, including `?write[database]=…` in a URL), pooled `direct` endpoints and host or port lists are refused, because each could send writes to another host or database.
  - **When it runs:** it is re-checked as each command starts, including under `--env=testing`, where Laravel itself doesn't raise command events. Refused commands print "This command is prohibited from running in this environment." and exit with failure before any connection is made.
- **PHPUnit.** `phpunit.xml` forces `DB_URL` empty alongside `DB_CONNECTION`/`DB_DATABASE`, and `TestingDatabaseGuard` judges the same effective (URL-merged) target.

For the development database `zylu_ems`, use only `php artisan migrate` and `php artisan db:seed` (see "What re-seeding overwrites" above). **Never run `migrate:fresh` against `zylu_ems`.** The guard refuses it.

## 8. Test database

Feature and repository tests run on a dedicated **MySQL** schema `zylu_ems_testing`, not SQLite, so ENUM, FK, collation and unique behaviour match production. `RefreshDatabase` wraps each test in a transaction.

**Setup gate (C7):** neither `zylu_ems` nor `zylu_ems_testing` (nor the `zylu` user) exists yet. They are created in M1 only after explicit human approval of the exact SQL. MySQL server configuration is never modified.

## 9. Date and time storage

- `joining_date` is `DATE`: a pure calendar date with no timezone (C5).
- `created_at` and `updated_at` are stored in **UTC**. The connection timezone is forced to `+00:00`, because the local MySQL system timezone is IST.
- No query uses `CURDATE()` or `NOW()`. The business date comes from the request-scoped `BusinessDate` (backed by the PHP `Clock`) and is passed in as a bound parameter: the highlighted cutoff (ADR-002 §3, §5).
- The highlighted predicate (`status = 'active' AND joining_date < :cutoff`) is proven equal to the domain policy by a MySQL-backed equivalence test over about 1,200 rows (±45 days around each tested cutoff), active and inactive, across leap, non-leap and century dates (ADR-002 §6, TESTING_STRATEGY §5.3).
