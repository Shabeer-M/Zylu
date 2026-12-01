# ADR-001: Strict-but-pragmatic Clean Architecture

| | |
|---|---|
| Status | Proposed — pending human approval |
| Date | 2026-12-01 |
| Decision drivers | D12, NFR-01, NFR-02, assessment goals |

## Context

The assessment must demonstrate Clean Architecture, SOLID and dependency injection on both the Laravel backend and the Flutter frontend. The domain is small: two aggregates (Employee, Department), authentication and one non-trivial business rule. Full ceremony (a command bus, interfaces for everything, CQRS) would hide the design rather than show it.

## Decision

1. **Four layers on the backend** (Domain, Application, Infrastructure, Presentation/Http) and **three per feature on the frontend** (Domain, Data, Presentation), with dependencies pointing inwards only ([ARCHITECTURE.md §2](../ARCHITECTURE.md#2-the-dependency-rule)).
2. **Interfaces only at real boundaries**, where an implementation is swapped or faked:
   - Repositories (Eloquent vs in-memory fakes in tests).
   - `Clock` (system vs fixed).
   - `Authenticator` (Sanctum vs fake).
   - `SessionStore` (secure storage vs browser) in Flutter.
   
   Use cases and the highlight policy are concrete classes. Their tests exercise them directly.
3. **The Domain is framework-free**: no Laravel, Eloquent, Carbon, Flutter or Dio. Date logic uses PHP `DateTimeImmutable` wrapped in a `CalendarDate` value object.
4. **One use case per operation**, each with a single `execute()` (PHP) or `call()` (Dart) method. No generic base interfaces unless a caller needs polymorphism.
5. **Laravel conventions where they don't violate boundaries**: `app/Http` stays where Laravel expects it. Form Requests, API Resources, route model constraints, the exception handler hook, service providers and migrations are used as normal.
6. **Entities are not Eloquent models.** Mappers in Infrastructure convert between them. Eloquent models never leave Infrastructure.
7. **Rules are enforced by tests**, not only by convention: architecture guard tests on both sides ([TESTING_STRATEGY.md §3](../TESTING_STRATEGY.md#3-architecture-guard-tests)).

## Consequences

**Positive:** the business rule and use cases are unit-testable without a database or HTTP. Infrastructure is replaceable. The boundaries are visible to reviewers. The dependency rule cannot regress silently.

**Negative:** more files than a typical Laravel CRUD app (entity + model + mapper per aggregate). Mapping code must be kept in sync. This is mitigated by mapper round-trip tests.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Conventional Laravel MVC (fat models, logic in controllers) | Violates the required architecture. The highlight rule would leak into models, resources and SQL. |
| Full DDD/CQRS with a command bus and separate read models | Over-engineering for two aggregates. Explicitly discouraged by the brief. |
| Eloquent models as domain entities | Couples the Domain to the ORM and makes pure unit tests impossible. |
| Interfaces for every use case | No polymorphic consumer exists, so they would be indirection without benefit. |
