# Admin dashboard

The administrator dashboard is part of the existing Flutter application (Web, Android, iOS). It reuses the design system, the Clean Architecture layers, BLoC, `get_it`, the shared Dio client and GoRouter. No second frontend framework was introduced.

| Dashboard | Departments |
|---|---|
| ![Dashboard on desktop](screenshots/dashboard-desktop.png) | ![Departments on desktop](screenshots/departments-desktop.png) |

| Phone | Tablet |
|---|---|
| ![Dashboard on a phone](screenshots/dashboard-phone.png) | ![Dashboard on a tablet](screenshots/dashboard-tablet.png) |

## Routes

| Route | Screen | Notes |
|---|---|---|
| `/login` | Sign in | Public |
| `/dashboard` | Overview | Where a signed-in administrator lands |
| `/employees` | Employee directory | Search, filters, sorting, pagination (infinite scroll) |
| `/employees/new`, `/employees/:id`, `/employees/:id/edit` | Create, details, edit | Delete is on the details page, with confirmation |
| `/departments` | Department management | Search, sort, pages, create, edit, details, delete |
| `/api-docs` | API documentation | Links to Swagger UI and the OpenAPI JSON |
| `/profile` | Administrator profile | Name, email, role, environment; sign out |

Every route is deep-linkable, survives a browser refresh and is protected: a signed-out visit goes to `/login?from=<route>` and returns there after sign-in.

## Navigation

* **Desktop (≥ 1024 dp):** sidebar with Dashboard, Employees, Departments, API documentation, Profile, and the signed-in user with a sign-out button.
* **Tablet (600–1023 dp):** a slim rail with the same five destinations.
* **Phone (< 600 dp):** top bar plus a bottom bar (Dashboard, Employees, Departments, Profile). API documentation and sign-out are in the account menu. Detail and form pages hide the bottom bar.

## Overview page

Five cards and a list, **all from one request** (`GET /api/v1/dashboard/summary`):

| Card | Source field |
|---|---|
| Total employees | `data.employees.total` |
| Active employees | `data.employees.active` |
| Inactive employees | `data.employees.inactive` |
| Departments | `data.departments.total` |
| More than 5 years | `data.employees.long_service` |
| *Recently joined* (list of five) | `data.recent_employees` |

**The business rule stays in the backend.** `long_service` is counted by the API with the same cutoff as `GET /employees?highlighted=true`, so the two can never disagree; the app only displays it. An architecture test forbids date arithmetic in the dashboard, employees and departments features and a test proves the number shown is the API's, not one derived from the recent list. States: loading placeholders (never zeros), a full error state with retry, a "showing the last figures" banner when a refresh fails, and an empty state for the recent list.

## Employees

List, details, create, edit and delete as before (see the README), with `employee_code`, name, email, phone, department, joining date, status, years of service and the green highlight indicator as returned by the API.

## Departments

* List with the **employee count** per department, search, sort (name, newest, oldest) and Previous/Next pagination with "Showing 1–10 of 25".
* **Create / edit** in a dialog; the server's validation (for example a taken name, compared case-insensitively) is shown on the field and the dialog stays open.
* **Details** dialog with description and count, plus Edit and Delete.
* **Delete** asks for confirmation. A department that still has employees explains why it cannot be deleted (the API would answer `409 DEPARTMENT_HAS_EMPLOYEES`; if the count was stale and the API refuses anyway, the app shows the same explanation and refreshes the counts).
* Creating, editing or deleting also refreshes the department dropdowns used by the employee screens.

## Administrators and security

* The system keeps **one administrator role** and **no public registration**. Accounts are provisioned by an operator (`php artisan db:seed --class=AdminUserSeeder`, see the README and [DEPLOYMENT.md](DEPLOYMENT.md)).
* **No administrator-management screens or endpoints were added.** Creating or editing administrators through an API needs a privilege model, an audit trail and likely a schema change, which the single-role design deliberately avoids; see [ARCHITECTURE_DECISIONS.md](ARCHITECTURE_DECISIONS.md) (AD-3). The Profile page shows the signed-in administrator from `GET /auth/me`; it never shows a password or token.
* Every privileged endpoint is behind `auth:sanctum` (a test enumerates every route). Web sessions use an HttpOnly, Secure (production) cookie with CSRF; mobile uses a bearer token in secure storage.

## Design and behaviour

White-first light theme from the central design tokens. Loading, empty and error states use the shared illustrated components. Animations respect the operating system's reduced-motion setting. Layouts were checked in widget tests at 320, 390, 800, 1023, 1024, 1440 and 1920 px with normal and 1.5× text, and in Chrome at 320, 390, 800 and 1440 px.

## Tests

`frontend/test/features/dashboard`, `frontend/test/features/departments/department_management_test.dart`, `frontend/test/features/shell_pages_test.dart` and `frontend/test/core/app_router_test.dart` cover the data sources, repositories, BLoCs/Cubit, every page state, the dialogs, navigation, protected routes and overflow at every size.
