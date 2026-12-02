# ADR-002: Employee highlighting rule

| | |
|---|---|
| Status | Proposed. Decisions confirmed in Phase 1 review (C5) and technical review (2026-12-01). Awaiting final spec approval. |
| Date | 2026-12-01 |
| Decision drivers | D1, D2, BR-1..BR-10, C5, technical review items 1–2 |

## Context

Employees must be highlighted in green when they are **active** and have completed **more than five calendar years** of service. The approved decisions are:

- "More than" is strict. Exactly five years does not qualify. Five years and one day does.
- Joiners on 29 February have their anniversary on 28 February in non-leap years.
- Calculations are calendar-based, never 365-day approximations.
- The backend owns the rule and returns `is_highlighted`. Flutter never recalculates it.
- Time must be injectable for tests. The business timezone is `Asia/Kolkata`.
- Derived values are never stored.

The rule is needed in **two places** on the backend:

1. Per employee, to produce `is_highlighted` and `years_of_service` in responses.
2. In a database query, for `GET /employees?highlighted=true|false`, so that pagination counts are correct.

If those two implementations disagree, even on one leap-day date, the filter and the badge contradict each other.

Separately, "today" must be the **same date for everything within one request**. Injecting a `Clock` everywhere does not guarantee this: two components calling `clock.today()` either side of midnight IST would get different dates.

## Decision

### 1. `CalendarDate`: explicit date-only arithmetic

`App\Domain\Shared\Time\CalendarDate` is an immutable value object holding three integers `(year, month, day)`. It has no time and no timezone. It does **not** use `DateTimeImmutable::modify()`, Carbon, or any library overflow behaviour. Every rule is written out explicitly:

```text
isLeapYear(y)        = (y % 4 == 0 AND y % 100 != 0) OR (y % 400 == 0)      // 2000 leap, 1900/2100 not

fromString(s)        : s must match ^\d{4}-\d{2}-\d{2}$ AND checkdate(m, d, y) must be true
                       (rejects 2023-02-29, 2026-13-01, 2026-1-1)

addYearsClamped(n)   : y' = y + n
                       IF m == 2 AND d == 29 AND NOT isLeapYear(y')  → (y', 2, 28)    // anniversary rule (D2)
                       ELSE                                            → (y', m, d)

subYearsRolling(n)   : y' = y − n
                       IF m == 2 AND d == 29 AND NOT isLeapYear(y')  → (y', 3, 1)     // cutoff rule (see §4)
                       ELSE                                            → (y', m, d)

compare(a, b)        : compare (year, month, day) lexicographically
                       (equivalently the integer key y·10000 + m·100 + d)
```

`fromString` and the constructor both validate with `checkdate()`, so an invalid date cannot exist as a `CalendarDate`. Only the two year-shifting methods can produce 29 February in a non-leap target year, and both handle it explicitly.

### 2. `Clock`: the source of "today"

`App\Domain\Shared\Time\Clock` is an interface:

```php
interface Clock
{
    public function today(): CalendarDate; // current date in the business timezone
}
```

- `SystemClock` (Infrastructure) reads the current instant via `Carbon::now()` and converts it to `config('app.business_timezone')` (`BUSINESS_TIMEZONE=Asia/Kolkata`). It then builds a `CalendarDate` from the resulting Y-m-d.
- `FixedClock` (tests) returns a chosen date. `SequenceClock` (tests) returns a different date on each call, used to prove request-scoping (§3).
- `APP_TIMEZONE` stays `UTC` for stored timestamps.

### 3. Request-scoped business date

`App\Application\Shared\BusinessDate` is a small **pure-PHP** class in the Application layer, with no Laravel or HTTP imports:

```php
final class BusinessDate
{
    private ?CalendarDate $today = null;

    public function __construct(private readonly Clock $clock) {}

    public function today(): CalendarDate
    {
        return $this->today ??= $this->clock->today();   // Clock is read at most once per instance
    }
}
```

**Scoping.** `Infrastructure/Providers/DomainServiceProvider` registers it with Laravel's `$this->app->scoped(BusinessDate::class, …)`. Laravel creates one instance per request lifecycle and discards scoped instances when the next request, Octane request or queued job begins. Every consumer resolved during a request therefore shares **one** instance, and so one date. The HTTP-specific scoping lives only in Infrastructure. The Domain sees only `CalendarDate` and `Clock`.

> **Implementation note (M2).** Verified in the Laravel 13 source: the framework resets scoped instances only between **queued jobs** (the queue worker flushes them before every job), and Octane between its requests. The plain HTTP kernel does **not**. Under PHP-FPM or `php artisan serve` each request is a fresh process, but a long-lived container handling several requests would reuse a captured date.
>
> `App\Http\Middleware\ResetBusinessDate` is therefore registered as the **first global middleware**. It forgets the `BusinessDate` instance at the **start** of every HTTP request, before any other middleware, routing or validation, without resolving it or reading the clock, so the date is still captured lazily, once per request. Resetting at the start also discards instances created by an exception that escaped the kernel, by code that ran before the request, or by a previous request's termination callbacks. Termination callbacks themselves see their own request's date. An earlier end-of-request `RequestHandled` listener was replaced because it missed those three paths. Covered by `Feature\Time\BusinessDateRequestLifecycleTest` and `Unit\Http\ResetBusinessDateTest`.

**Single consumer rule.** Only `BusinessDate` depends on `Clock`. Every other component that needs "today" depends on `BusinessDate`. This is enforced by an architecture test:

| Consumer | Uses |
|---|---|
| `ListEmployees` / `GetEmployee` / `CreateEmployee` / `UpdateEmployee` use cases | `$asOf = $businessDate->today()` once at the start of `execute()`. They pass `$asOf` explicitly to the policy and repository filter, and return it in the output DTO. |
| `LongServiceHighlightPolicy` | Receives `today` as a **parameter**. It never reads a clock, so it stays pure. |
| `highlighted` filter | `policy.qualifyingJoinedBefore($asOf)` → bound parameter `:cutoff` |
| `is_highlighted`, `years_of_service` | `policy.isHighlighted(…, $asOf)`, `policy.completedYears(…, $asOf)` |
| `meta.as_of` | `$asOf` taken from the output DTO. The Resource never reads a clock. |
| `JoiningDateNotInFuture` validation rule (Http) | `BusinessDate::today()`, the **same scoped instance** the use case later reads |
| Seeders (CLI) | One `BusinessDate` per command run, so the whole seed uses one date |

**Crossing midnight.** Validation runs before the controller. If the request crosses midnight IST between validation and the use case, both still see the date captured by the first read. A request therefore can never validate against one date and compute against another.

**Testability.**
- Unit test: `BusinessDate` with a `SequenceClock` returns the first date on every call, and the clock is called exactly once.
- Feature test: bind a `SequenceClock` that would return 2026-11-30 and then 2026-12-01. Submit `POST /employees` and `GET /employees?highlighted=true`. Assert that validation, `is_highlighted`, the filter and `meta.as_of` all use the first date, and that the clock was read once per request.
- Feature test: two consecutive requests get **fresh** `BusinessDate` instances. The second request sees the clock's next date, which proves the scope resets.

### 4. Domain policy, the single source of truth

`App\Domain\Employee\Services\LongServiceHighlightPolicy` is pure and stateless. "Today" is always passed in:

```text
THRESHOLD_YEARS = 5

fifthAnniversary(joining)              = joining.addYearsClamped(5)
isHighlighted(status, joining, today)  = status == ACTIVE  AND  today > fifthAnniversary(joining)    // strict
completedYears(joining, today)         = max n ≥ 0 such that joining.addYearsClamped(n) ≤ today
qualifyingJoinedBefore(today)          = today.subYearsRolling(5)                                    // exclusive cutoff

invariant: for every joining, today:  joining < qualifyingJoinedBefore(today)  ⇔  today > joining.addYearsClamped(5)
```

**Why the cutoff rolls forward to 1 March.**
- `addYearsClamped(5)` never decreases as the joining date increases, so the qualifying joining dates form a prefix: `joining < cutoff`.
- The first non-qualifying joining date is `today − 5 years`.
- The exception is when `today − 5 years` would be 29 February in a non-leap year. Every joining date up to and including 28 February of that year then has its anniversary at or before 28 February, which is strictly before `today` (29 February). So the first non-qualifying date is **1 March**.

Example: today is 2028-02-29. A joiner on 2023-02-28 has anniversary 2028-02-28, which is before today, so they qualify. A clamped cutoff of 2023-02-28 would wrongly exclude them.

### 5. Database filtering uses the policy's cutoff

The repository never re-implements the rule. It receives the cutoff as a plain date parameter:

- `highlighted=true` → `status = 'active' AND joining_date < :cutoff`
- `highlighted=false` → `NOT (status = 'active' AND joining_date < :cutoff)`, i.e. `status <> 'active' OR joining_date >= :cutoff`

No SQL date functions (`CURDATE()`, `NOW()`, `DATE_SUB`, `TIMESTAMPDIFF`) are used.

### 6. Equivalence, proven at two levels

1. **Pure unit test (exhaustive).** For every `today` from 2022-01-01 to 2030-12-31 and every `joining` from 2014-01-01 to `today`, assert `policy.isHighlighted(ACTIVE, j, t) === j.isBefore(policy.qualifyingJoinedBefore(t))`. A Phase 1 Python prototype ran this check over 15,008,442 pairs and found 0 mismatches. The naive clamped cutoff produced 2 mismatches. The PHP test may sample to stay fast, but it must cover every 28 February, 29 February and 1 March in the range.
2. **Database equivalence test (MySQL).**
   - Insert one **active** and one **inactive** employee for every joining date within **±45 days of each tested cutoff** (about 1,200 rows). *Implemented in M3 (`Feature\Persistence\HighlightedFilterEquivalenceTest`); this replaces the originally planned 2018–2025 range of ~5,800 rows. Rows far from every cutoff add no boundary information, and the windows include both sides of every cutoff.*
   - For each `today` in a set covering: every day from 20 February to 5 March in 2023 (non-leap), 2024 (leap), 2025 (non-leap) and 2028 (leap); the exact-5-years and 5-years-plus-1-day dates of a mid-year joiner; and 2100-02-28 / 2100-03-01 (century non-leap; joiners for it are added specifically).
   - Run the **real repository query** with `highlighted=true` and `highlighted=false`.
   - Assert that the returned id sets equal, respectively, the set and complement computed in PHP by `policy.isHighlighted(status, joining, today)` over all rows.
   - Assert that the two sets are disjoint and that their union is all rows.

   This proves the SQL predicate, the bound cutoff parameter, MySQL `DATE` comparison and the policy agree, for active and inactive employees alike. M3 verification: replacing `<` with `<=` in the repository makes this test fail.

### 7. Exposure

The API returns, per employee:

```json
{ "years_of_service": 5, "is_highlighted": true }
```

It also returns `meta.as_of`, the single business date used for the whole response.

### 8. Flutter

Flutter maps `is_highlighted` and `years_of_service` into the `Employee` entity unchanged. It contains **no** date arithmetic for this rule (an architecture test checks this). The UI shows the badge only when `isHighlighted` is true.

The Flutter date picker limits `joining_date` to the device's date as a convenience only. The server's business-date validation is authoritative. If the device date is ahead of the business date, the API returns 422 and the form shows it as a field error.

### 9. Forbidden

- Reading the current time for business decisions anywhere except `SystemClock`, which is reached only through `BusinessDate`. Domain, Application and Http must not call `now()`, `today()`, `Carbon::now()`, `date()` or `new DateTime()`.
  - Infrastructure may use instants for **technical** timestamps only (Eloquent `created_at`, Sanctum token expiry). These are not business dates.
- SQL date functions in employee queries.
- Any `/ 365`, `diffInDays`, `diffInYears` or Carbon `addYears`/`subYears` for service length or the cutoff.

## Worked examples

| Joining | Today | Status | Fifth anniversary | Cutoff (`today.subYearsRolling(5)`) | Highlighted | Years |
|---|---|---|---|---|---|---|
| 2020-12-01 | 2026-12-01 | active | 2025-12-01 | 2021-12-01 | yes | 6 |
| 2021-12-01 | 2026-12-01 | active | 2026-12-01 | 2021-12-01 | **no** (exactly 5) | 5 |
| 2021-11-30 | 2026-12-01 | active | 2026-11-30 | 2021-12-01 | **yes** (+1 day) | 5 |
| 2020-02-29 | 2025-02-28 | active | 2025-02-28 | 2020-02-28 | no (equal) | 5 |
| 2020-02-29 | 2025-03-01 | active | 2025-02-28 | 2020-03-01 | yes | 5 |
| 2019-02-28 | 2024-02-29 | active | 2024-02-28 | **2019-03-01** (rolled) | yes | 5 |
| 2019-03-01 | 2024-02-29 | active | 2024-03-01 | **2019-03-01** (rolled) | no | 4 |
| 2018-12-01 | 2026-12-01 | inactive | 2023-12-01 | 2021-12-01 | no (inactive) | 8 |

## Consequences

**Positive**
- The rule exists once, in pure PHP with explicit arithmetic, and is unit-testable without a database or framework.
- The filter and the badge are proven equal at both the pure and the database level.
- One business date per request, including across midnight.
- No derived data is stored.

**Negative / trade-offs**
- `years_of_service = 5` can appear alongside `is_highlighted = true` (5 years and N days). This is documented, and the UI badge reads "More than 5 years".
- One extra small class (`BusinessDate`) and a scoped container binding.
- `joining_date` validation needs a custom rule instead of Laravel's `today` keyword.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| `TIMESTAMPDIFF(YEAR, joining_date, CURDATE()) > 5` in SQL | Duplicates the rule. Uses the DB server clock and timezone. Leap semantics differ from D2. Untestable with a fixed clock. |
| `diffInDays / 365 > 5` | Violates BR-9. Wrong around leap years. |
| Carbon `addYears` / `subYears` (or `DateTime::modify('+5 years')`) | Implicit overflow behaviour (29 Feb + 1 year → 1 March) conflicts with D2. The review requires explicit handling. |
| Stored `is_highlighted` column plus a nightly job | Violates BR-7. Goes stale. |
| Injecting `Clock` directly into every consumer | Does not guarantee one date per request across midnight (review item 1). |
| Reading the date once in middleware and storing it on the `Request` | Couples Application and validation to the HTTP request object. The scoped `BusinessDate` gives the same guarantee and also works for CLI seeders and queued jobs. |
| Recalculating in Flutter | Violates BR-8. The device clock and timezone are untrusted. |
