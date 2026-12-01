# Product Requirements Document — Zylu Employee Management System

| | |
|---|---|
| Status | **Approved with clarifications** (Phase 1 review, 2026-12-01). See §9. |
| Last updated | 2026-12-01 |
| Related | [REQUIREMENTS.md](REQUIREMENTS.md) · [ARCHITECTURE.md](ARCHITECTURE.md) · [API_SPECIFICATION.md](API_SPECIFICATION.md) |

## 1. Purpose

Zylu needs a small, production-quality Employee Management System that lets an authenticated HR administrator view and maintain the employee directory. The defining feature is **long-service recognition**: employees who are **active** and have served **more than five calendar years** are visually highlighted in green.

The project is also a technical assessment. It must demonstrate strict-but-pragmatic Clean Architecture, SOLID, dependency injection, testability and specification-driven AI-native development.

## 2. Users

| Persona | Description | Needs |
|---|---|---|
| HR Administrator (primary) | Maintains employee records. Uses a phone (Android/iOS) or a desktop browser (Web). | Find employees quickly. Spot long-serving active staff at a glance. Keep records accurate. |
| Reviewer (secondary) | Zylu engineer assessing the submission. | Clear architecture, reproducible setup, honest tests, traceable AI-assisted process. |

There is a single **Administrator** role. Public registration is disabled. Administrator accounts are provisioned only through database seeding or by an authorised operator (see [SECURITY_DESIGN.md](SECURITY_DESIGN.md)).

## 3. Goals

1. Display all employees, paginated, with long-service employees highlighted in green **and** marked with a non-colour indicator.
2. Make the backend the single authority for the highlighting rule (`is_highlighted`).
3. Provide full employee CRUD (hard delete), search, filters (status, department, highlighted) and pagination on Android, iOS and Web.
4. Secure every employee and department endpoint with Laravel Sanctum.
5. Deliver an architecture and test suite a reviewer can follow and trust.

## 4. Non-goals

- Payroll, leave, attendance, documents or any HR process beyond the directory.
- Additional roles, a permissions matrix or any RBAC beyond the single Administrator role.
- Public or self-service registration, password reset emails, multi-tenancy.
- Department management screens in Flutter. Laravel provides complete department CRUD APIs, and Flutter consumes departments read-only (form selection and list filter).
- Automatic employee-code generation. Codes are entered by the administrator and validated by the backend.
- Local iOS build, simulator execution and iOS verification. iOS remains a target platform, but verification is pending an environment with Xcode (§9).
- Offline mode and push notifications.

## 5. User stories

| ID | Story |
|---|---|
| US-01 | As an administrator, I can log in with email and password so that only authorised people see employee data. |
| US-02 | As an administrator, I see a paginated list of all employees so that I can browse the directory. |
| US-03 | As an administrator, I see active employees with more than five years of service highlighted in green with a "More than 5 years" badge, so that I can recognise long service at a glance. |
| US-04 | As an administrator, I can clearly tell inactive employees apart from active ones. |
| US-05 | As an administrator, I can search by name, email or employee code. |
| US-06 | As an administrator, I can filter by status, department and highlighted (long-service) employees, and combine filters. |
| US-07 | As an administrator, I can open an employee's details. |
| US-08 | As an administrator, I can create and edit employees with clear validation messages. |
| US-09 | As an administrator, I can permanently delete an employee after confirming. |
| US-10 | As an administrator, I can log out, and my session or token is revoked. |
| US-11 | As an administrator, I get the same capabilities on Android, iOS and Web, with layouts suited to each screen size. |

## 6. Core business rule (summary)

An employee is highlighted **only when** `status = active` **and** today is strictly after their fifth joining anniversary. The full definition, the leap-day handling and the algorithm are in [ADR-002](adr/ADR-002-employee-highlighting-rule.md).

| Example | Highlighted |
|---|---|
| Active, 6 years | Yes |
| Active, exactly 5 years | No |
| Active, 5 years and 1 day | Yes |
| Active, 4 years | No |
| Inactive, 8 years | No |
| Inactive, 2 years | No |

## 7. Success criteria

- Every acceptance criterion in [REQUIREMENTS.md §7](REQUIREMENTS.md#7-acceptance-criteria) passes, verified by automated tests where possible and manual checks on each platform otherwise.
- The highlighting boundary test matrix ([TESTING_STRATEGY.md §4](TESTING_STRATEGY.md#4-highlighting-boundary-matrix)) passes on the backend.
- A new developer can set up and run backend, Flutter Web and Android from the README in under 30 minutes.
- Android and Web are verified locally. iOS is reported honestly as "configured, not verified (pending Xcode)". No iOS result is claimed.
- `AI_DEVELOPMENT_LOG.md` truthfully records prompts, decisions, reviews and test runs.

## 8. Release scope

A single release delivered through milestone PRs M0–M11 (see [ROADMAP.md](ROADMAP.md)).

## 9. Approved clarifications (Phase 1 review, 2026-12-01)

| # | Topic | Clarification |
|---|---|---|
| C1 | Administrator role | A single Administrator role. No additional roles, permissions matrix or RBAC. Accounts are provisioned through database seeding or an authorised operator. Public registration is disabled. |
| C2 | Department management | Laravel provides complete Department CRUD APIs. Flutter is read-only for departments: selection in employee create/edit forms and filtering in the employee list. No department management screens in Flutter. |
| C3 | iOS scope | Android, iOS and Web stay target platforms, with platform-compatible architecture and configuration. Xcode is not installed, so local iOS build, simulator execution and verification are excluded from the locally verified acceptance criteria. No iOS pass is claimed, and iOS verification is documented as pending an environment with Xcode. Android and Web are verified wherever the environment supports them. |
| C4 | Employee codes | Entered by the administrator. Unique and validated by the backend. No automatic generation unless a later approved requirement changes this. |
| C5 | Timezone and date semantics | Business timezone `Asia/Kolkata`. Date-only semantics for joining dates and the highlighting rule. Timestamps stored in UTC. The injected Clock and the highlighting policy use the business timezone consistently. The anniversary calculation and the database highlighted filter use exactly the same business-date semantics. 29 February → 28 February in non-leap years. Automated leap and non-leap boundary tests. No 365-day approximations. |
| C6 | Web authentication and hosting | Keep Sanctum cookie-based auth for Flutter Web, with the web app and API deployed under compatible domains. Cookie, CORS, CSRF and stateful-domain configuration documented. Mobile uses Sanctum bearer tokens in platform-secure storage. No auth tokens in browser `localStorage`. Any fallback must be explicitly documented and tested, never a silent weakening of security. |
| C7 | Database setup | No databases, database users or MySQL configuration changes during specification. M1 requests explicit approval before database setup. |
| C8 | PHPUnit compatibility | Verify Laravel 13.44 + PHP 8.6 + PHPUnit 13.4 + testing dependencies before implementation. Do not override starter constraints blindly. Record the decision (PLATFORM_CONFIGURATION §1.3). |
