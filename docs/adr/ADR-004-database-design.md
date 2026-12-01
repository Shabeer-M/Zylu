# ADR-004: Database design

| | |
|---|---|
| Status | Proposed — pending human approval |
| Date | 2026-12-01 |
| Decision drivers | D3, D4, BR-6, BR-7, BR-11, NFR-05 |

## Context

The system stores employees, departments and administrator accounts in MySQL. Highlight status and years of service must be derived, never stored. Deleting employees is permanent. A department must exist for every employee.

## Decision

1. **Two domain tables**, `departments` and `employees`, in 3NF. `employees.department_id` is `BIGINT UNSIGNED NOT NULL` with an FK to `departments.id`, **`ON DELETE RESTRICT`, `ON UPDATE CASCADE`**.
2. **`joining_date` is `DATE`** (date-only), so timezones cannot shift it.
3. **`status` is `ENUM('active','inactive')` with default `active`.** MySQL strict mode rejects invalid values. The PHP backed enum `EmploymentStatus` mirrors it.
4. **No derived columns**: `years_of_service`, `is_highlighted` and similar are computed per request (ADR-002). This is verified by a schema test.
5. **Uniqueness** at the database level for `employees.email`, `employees.employee_code` and `departments.name`. With the `utf8mb4_0900_ai_ci` collation these are case-insensitive. Emails are also normalised to lowercase in the application.
6. **Indexes** sized to the queries we actually run: `(status, joining_date)` for the highlighted and status filters, `(joining_date)` for sorting, `(last_name, first_name)` for default sorting, plus the FK and unique indexes.
7. **Hard delete** for employees (no `deleted_at`). Department deletion is refused while employees reference it: a `409` from the use case, with the FK as the backstop.
8. **Framework tables kept only where used**: `users`, `personal_access_tokens`, `sessions` (web SPA), `cache` (rate limiter). `password_reset_tokens` and the queue tables are removed.
9. **MySQL for tests** (`zylu_ems_testing`) so constraint behaviour matches production. The schema and user are created in M1 only after explicit approval (C7).
10. **Seeds are relative to the seeding date** for boundary demonstrations, plus a fixed 29 February joiner.

## Consequences

**Positive:** integrity is guaranteed even if application checks are bypassed. Highlight data can never go stale. Filters are index-backed.

**Negative:** `ENUM` changes need a migration (acceptable for a two-value status). *Contains* search is not index-assisted. A FULLTEXT index is the documented upgrade if data grows. The MySQL-only test suite requires a local MySQL server, which is available on this machine.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| `is_active` boolean | Less expressive and harder to extend (e.g. `on_leave`) than an enum. A named status reads better in the API. |
| `VARCHAR` + `CHECK` constraint for status | Equivalent integrity, but Laravel's schema builder has no CHECK support, so it would need raw SQL. ENUM is natively supported. |
| `ON DELETE CASCADE` on department | Silently destroys employee records. |
| `ON DELETE SET NULL` | Conflicts with "every employee has a department" (A4). |
| Soft deletes | Contradicts approved decision D4 (hard delete). |
| SQLite for tests | Different ENUM, FK and collation semantics would hide real defects. |
| Stored or generated column for `is_highlighted` | Depends on "today", so it cannot be a deterministic generated column, and storing it violates BR-7. |
