# Architecture

| | |
|---|---|
| Status | Draft. Updated for Phase 1 review clarifications and technical review TR1–TR6 (2026-12-01). Implemented through M11 and the UI redesign on the local branch chain; no formal final approval is recorded in this repository, so the status stays Draft pending human review (2026-12-02). |
| Last updated | 2026-12-01 |
| ADRs | [001 Clean Architecture](adr/ADR-001-clean-architecture.md) · [002 Highlighting](adr/ADR-002-employee-highlighting-rule.md) · [003 Auth](adr/ADR-003-authentication.md) · [004 Database](adr/ADR-004-database-design.md) · [005 Flutter](adr/ADR-005-flutter-architecture.md) |

## 1. System context

```mermaid
flowchart LR
    subgraph Clients["Flutter app (one codebase)"]
        A[Android] 
        I[iOS]
        W[Web]
    end
    A -- "HTTPS + Bearer token" --> API
    I -- "HTTPS + Bearer token" --> API
    W -- "HTTPS + Sanctum session cookie + XSRF" --> API
    API["Laravel 13 REST API<br/>/api/v1"] --> DB[(MySQL<br/>utf8mb4)]
```

Repository layout (monorepo):

```text
zylu-employee-management/
├── backend/                Laravel 13 API
├── frontend/               Flutter app (Android, iOS, Web)
├── docs/                   Specifications and ADRs (this folder)
├── README.md
└── AI_DEVELOPMENT_LOG.md
```

## 2. The dependency rule

Source-code dependencies point **inwards only**.

```mermaid
flowchart TB
    P["Presentation<br/>(HTTP controllers, requests, resources / Flutter pages, widgets, BLoCs)"]
    App["Application<br/>(use cases, DTOs) — Laravel only"]
    D["Domain<br/>(entities, value objects, policies, repository contracts)"]
    Inf["Infrastructure / Data<br/>(Eloquent, repositories, Sanctum, Dio, storage)"]
    P --> App --> D
    Inf --> D
    Inf -.implements.-> D
    P -. "wired by DI only" .-> Inf
```

| Layer | May depend on | Must not depend on |
|---|---|---|
| Domain | PHP standard library / pure Dart (plus `equatable`, see ADR-005) | Laravel, Eloquent, Carbon, HTTP, Flutter, Dio, storage |
| Application (Laravel) | Domain | Eloquent, HTTP, `Request`, facades |
| Infrastructure / Data | Domain, Application contracts, frameworks | Presentation |
| Presentation | Application (Laravel), including the request-scoped `BusinessDate` for validation rules. Domain use cases (Flutter). | Eloquent models and Dio directly |

The rule is enforced by **architecture tests** on both sides. They scan `use` and `import` statements in Domain and Application files and fail on forbidden namespaces or packages. See [TESTING_STRATEGY.md §3](TESTING_STRATEGY.md#3-architecture-guard-tests).

---

## 3. Backend (Laravel 13, PHP 8.6)

### 3.1 Structure

This refines the proposed structure. Changes are marked ✱ and explained in §3.2.

```text
backend/
├── app/
│   ├── Domain/
│   │   ├── Shared/                                   ✱
│   │   │   ├── Time/            CalendarDate.php, Clock.php
│   │   │   └── Pagination/      PageRequest.php, PaginatedResult.php
│   │   ├── Employee/
│   │   │   ├── Entities/        Employee.php
│   │   │   ├── ValueObjects/    DepartmentRef.php      ✱
│   │   │   ├── Enums/           EmploymentStatus.php
│   │   │   ├── Repositories/    EmployeeRepository.php            (interface)
│   │   │   ├── Services/        LongServiceHighlightPolicy.php
│   │   │   └── Exceptions/      EmployeeNotFound.php, DuplicateEmployee.php
│   │   └── Department/
│   │       ├── Entities/        Department.php
│   │       ├── Repositories/    DepartmentRepository.php          (interface)
│   │       └── Exceptions/      DepartmentNotFound.php, DepartmentHasEmployees.php  ✱
│   │
│   ├── Application/
│   │   ├── Shared/              BusinessDate.php (request-scoped "today", reads Clock once)   ✱
│   │   ├── Employee/
│   │   │   ├── UseCases/        ListEmployees, GetEmployee, CreateEmployee, UpdateEmployee, DeleteEmployee
│   │   │   └── DTOs/            EmployeeInput, EmployeeListCriteria, EmployeeOutput
│   │   ├── Department/
│   │   │   ├── UseCases/        ListDepartments, GetDepartment, CreateDepartment, UpdateDepartment, DeleteDepartment
│   │   │   └── DTOs/            DepartmentInput, DepartmentListCriteria, DepartmentOutput
│   │   └── Auth/
│   │       ├── Contracts/       Authenticator.php, LoginAttemptLimiter.php   ✱ (ports)
│   │       ├── UseCases/        Login (incl. failed-login limit), Logout, GetCurrentUser
│   │       ├── DTOs/            AuthMode, Credentials, AuthenticatedUser, IssuedToken, LoginResult, LoginThrottleKey
│   │       └── Exceptions/      InvalidCredentials, TooManyLoginAttempts, Unauthenticated
│   │
│   ├── Infrastructure/
│   │   ├── Persistence/
│   │   │   ├── Models/          EmployeeModel, DepartmentModel, User (Sanctum HasApiTokens)
│   │   │   ├── Repositories/    EloquentEmployeeRepository, EloquentDepartmentRepository
│   │   │   └── Mappers/         EmployeeMapper, DepartmentMapper
│   │   ├── Auth/                SanctumAuthenticator.php, CacheLoginAttemptLimiter.php   ✱
│   │   ├── Time/                SystemClock.php                   ✱
│   │   └── Providers/           DomainServiceProvider.php (all interface → implementation bindings)
│   │
│   └── Http/
│       ├── Controllers/Api/V1/  AuthController, EmployeeController, DepartmentController
│       ├── Requests/Api/V1/     LoginRequest, ListEmployeesRequest, StoreEmployeeRequest, UpdateEmployeeRequest, …
│       ├── Rules/               JoiningDateNotInFuture.php (uses BusinessDate → request's business date)   ✱
│       ├── Resources/Api/V1/    EmployeeResource, DepartmentResource, UserResource, PaginatedCollection
│       ├── Responses/           ApiErrorResponse.php              ✱
│       └── Exceptions/          ApiExceptionRenderer.php          ✱ (exception → status/code map)
├── bootstrap/app.php            routing, statefulApi(), exception rendering hook
├── bootstrap/providers.php      registers Infrastructure\Providers\DomainServiceProvider
├── config/                      app.php (+business_timezone), cors.php, sanctum.php, auth.php (User model path)
├── database/{migrations,factories,seeders}
├── routes/api.php               /api/v1 group
└── tests/{Unit,Feature,Architecture}
```

### 3.2 Refinements to the proposed structure, and why

| Change | Reason |
|---|---|
| `Domain/Shared/Time` (`CalendarDate`, `Clock`) | Both features and the highlight rule need date-only semantics and injectable time. One shared kernel avoids duplication (ADR-002). |
| `Domain/Shared/Pagination` | Repository contracts must not return `LengthAwarePaginator`, which is an Eloquent and Illuminate type. A tiny `PaginatedResult` keeps the Domain framework-free. |
| `Employee/ValueObjects/DepartmentRef` | An employee shows its department's name. The entity carries `DepartmentRef(id, name)` rather than a full `Department` aggregate, which keeps aggregates separate while avoiding N+1 lookups. |
| No `Domain/Auth` | Authentication has no business rules, only framework mechanics. An Application **port** (`Authenticator`) implemented by `SanctumAuthenticator` is enough. A User domain entity would be ceremony. |
| `User` model lives in `Infrastructure/Persistence/Models` | It is an Eloquent model. `config/auth.php` points to it. |
| Dedicated exception renderer | Keeps `bootstrap/app.php` short and makes the exception → HTTP map unit-testable. |
| `Http/Rules/JoiningDateNotInFuture` | Validation must use the request's business date from `BusinessDate`. Laravel's `today` keyword uses UTC (ADR-002 §3, C5). |
| `Application/Shared/BusinessDate` | Injecting `Clock` everywhere cannot guarantee one date per request across midnight. A request-scoped, pure-PHP memo of `Clock::today()` can (ADR-002 §3, TR1). |
| No `Application/*/Services`, no command bus, no generic `UseCase` interface | Each use case is one class with one public `execute()` method. Nothing would call a shared interface polymorphically, so it would add no value. |
| No transaction-manager port | Every write use case touches one aggregate, one row. If a multi-aggregate write appears, a `TransactionRunner` port is added then. |

### 3.3 Key components

| Component | Responsibility |
|---|---|
| `CalendarDate` | Immutable date-only value object. Clamped and rolling year arithmetic (ADR-002). |
| `Clock` / `SystemClock` | "Today" in `BUSINESS_TIMEZONE` (`Asia/Kolkata`). `SystemClock` is the only place that reads the current instant for business purposes (via `Carbon::now()`). It converts the instant to the business timezone and returns a `CalendarDate`. Bound as a singleton. Tests bind `FixedClock` or `SequenceClock`. Timezone-boundary tests keep `SystemClock` and freeze the instant with `Carbon::setTestNow()`. |
| `BusinessDate` (Application, pure PHP) | Memoises `Clock::today()` on first call. Bound with `$app->scoped()`, so every component in one request (validation rule, use case, output) gets the **same** date, and the next request gets a fresh instance. Only `BusinessDate` may depend on `Clock` (architecture test). |
| `JoiningDateNotInFuture` (Http rule) | Validates `joining_date ≤ BusinessDate::today()`, the same scoped date the use case will use. It replaces Laravel's `before_or_equal:today`, which uses UTC. |
| `Employee` entity | Immutable identity and attributes: id, code, names, email, phone, designation, `DepartmentRef`, `joiningDate: CalendarDate`, `status: EmploymentStatus`. **No** computed service fields. |
| `LongServiceHighlightPolicy` | `isHighlighted()`, `completedYears()`, `qualifyingJoinedBefore()`. Pure and stateless. |
| `EmployeeRepository` (interface) | `findById`, `paginate(EmployeeCriteria, PageRequest)`, `create`, `update`, `delete` (hard), `existsByEmployeeCode`, `existsByEmail`, `countByDepartment`. **M3:** the criteria are a Domain value object (`EmployeeCriteria` with search, status, department, `HighlightFilter` carrying the policy's cutoff, and the whitelisted `EmployeeSort`), because the Domain may not depend on Application DTOs. `DepartmentRepository` mirrors it and returns `DepartmentSummary` read models with an SQL `employees_count`. Eloquent adapters live in `Infrastructure/Persistence/{Models, Mappers, Repositories, Support}`. |
| `ListEmployees` use case | Reads `$asOf = BusinessDate::today()` once. Translates `highlighted` into the policy cutoff for `$asOf`, calls the repository, then maps each entity to `EmployeeOutput` (entity + `yearsOfService` + `isHighlighted`, all computed for `$asOf`). Returns `$asOf` for `meta.as_of`. |
| `Create/UpdateEmployee` | Verify the department exists and email/code are unique, persist, return output. DB unique constraint violations are translated to `DuplicateEmployee` (409) as a race-condition backstop. |
| `DeleteDepartment` | Refuses with `DepartmentHasEmployees` when `countByDepartment > 0`. The FK `RESTRICT` is the database backstop. |
| Controllers | `FormRequest → DTO → use case → Resource`. No queries, no rules. Typically 3–6 lines per action. |
| `ApiExceptionRenderer` | Maps Domain, Auth, Validation and HTTP exceptions to the error envelope (see [API_SPECIFICATION.md §3](API_SPECIFICATION.md#3-error-envelope)). |

### 3.4 Request flow: list employees

```mermaid
sequenceDiagram
    participant C as Client
    participant MW as auth:sanctum + throttle
    participant Ctl as EmployeeController@index
    participant Req as ListEmployeesRequest
    participant UC as ListEmployees
    participant Pol as LongServiceHighlightPolicy
    participant BD as BusinessDate (request-scoped)
    participant Repo as EloquentEmployeeRepository
    participant DB as MySQL
    C->>MW: GET /api/v1/employees?highlighted=true&page=2
    MW->>Ctl: authenticated
    Ctl->>Req: validate (whitelisted sort, ranges)
    Ctl->>UC: execute(EmployeeListCriteria)
    UC->>BD: today()  (same instance the validation rule used; Clock read once)
    UC->>Pol: qualifyingJoinedBefore(today)
    UC->>Repo: paginate(filter{status=active, joinedBefore=cutoff}, page)
    Repo->>DB: SELECT … JOIN departments … WHERE … LIMIT/OFFSET
    Repo-->>UC: PaginatedResult<Employee>
    UC->>Pol: isHighlighted / completedYears (per item)
    UC-->>Ctl: PaginatedResult<EmployeeOutput> + asOf
    Ctl-->>C: 200 {data, meta, links} via EmployeeResource
```

### 3.5 Dependency injection (backend)

All bindings are in `Infrastructure/Providers/DomainServiceProvider`:

| Abstraction | Implementation | Lifetime |
|---|---|---|
| `Clock` | `SystemClock` | singleton |
| `BusinessDate` | concrete (memoises `Clock`) | **scoped** (one per request, Octane request or queued job) |
| `EmployeeRepository` | `EloquentEmployeeRepository` | scoped (per request) |
| `DepartmentRepository` | `EloquentDepartmentRepository` | scoped |
| `Authenticator` | `SanctumAuthenticator` | per resolution (`bind`): it reads the current request (M4) |
| `LoginAttemptLimiter` | `CacheLoginAttemptLimiter` (Laravel `RateLimiter`, cache-backed) | per resolution |
| `LongServiceHighlightPolicy` | concrete (no interface; pure) | singleton |

Use cases are concrete classes resolved by Laravel's autowiring. No interfaces are needed for them.

### 3.6 Cross-cutting

- **Validation**: Form Requests (Presentation). Domain constructors also enforce invariants such as a valid `CalendarDate` and enum status, as defence in depth.
- **Errors**: Domain exceptions carry no HTTP knowledge. `ApiExceptionRenderer` maps them.
- **Logging**: Laravel log channel `stack`. Authentication failures are logged with email hash and IP, never passwords or tokens.
- **Time**: Domain, Application and Http never read the current time. Business code depends on `BusinessDate` (one date per request), and only `BusinessDate` depends on `Clock`. No query uses `CURDATE()` or `NOW()`. Infrastructure may use instants for technical timestamps (Eloquent timestamps, Sanctum `expires_at`). The architecture test `BusinessDateSourceTest` enforces all of this (ADR-002 §9).

---

## 4. Frontend (Flutter 3.47, Dart 3.13)

### 4.1 Structure

This refines the proposed structure. Changes are marked ✱ and explained in §4.2.

```text
frontend/
├── config/                          dev.android.json, dev.ios.json, dev.web.json, prod.example.json   ✱
├── lib/
│   ├── main.dart                    reads AppConfig, initialises DI, runApp(App)
│   ├── app.dart                     MaterialApp.router, theme, root BlocProvider<AuthBloc>   ✱
│   ├── core/
│   │   ├── config/                  app_config.dart (dart-define), environment.dart
│   │   ├── di/                      injection_container.dart (single composition root)
│   │   ├── error/                   failure.dart (sealed), result.dart (sealed Result<T>), exceptions.dart
│   │   ├── network/                 dio_factory.dart, api_error_mapper.dart, interceptors/{auth,xsrf,unauthorized,logging}.dart,
│   │   │                            http_adapter_{io,web}.dart (conditional import)
│   │   ├── session/                 session_expiry_notifier.dart                                        ✱
│   │   ├── routing/                 app_router.dart (go_router + auth redirect), routes.dart             ✱
│   │   ├── pagination/              page.dart (Page<T>, PageMeta) — pure Dart                            ✱
│   │   ├── theme/                   app_theme.dart, status_colors.dart (ThemeExtension), breakpoints.dart
│   │   ├── widgets/                 loading_view, error_view, empty_view, confirm_dialog, responsive_layout ✱
│   │   └── utils/                   debounce_transformer.dart, date_format.dart (display only)
│   └── features/
│       ├── auth/
│       │   ├── domain/              entities/auth_user.dart · repositories/auth_repository.dart ·
│       │   │                        usecases/{login,logout,restore_session}.dart
│       │   ├── data/                models/{auth_user_model,login_response_model}.dart ·
│       │   │                        datasources/{auth_remote_data_source,session_store,secure_session_store,browser_session_store}.dart ·
│       │   │                        repositories/auth_repository_impl.dart
│       │   └── presentation/        bloc/auth/ (app-wide) · bloc/login/ (page) · pages/login_page.dart
│       ├── departments/
│       │   ├── domain/              entities/department.dart · repositories/department_repository.dart · usecases/get_all_departments.dart
│       │   ├── data/                models/department_model.dart · datasources/… · repositories/…_impl.dart
│       │   └── presentation/        bloc/department_options/ (shared by list filter + form)
│       └── employees/
│           ├── domain/              entities/{employee,employee_draft,employee_query,employment_status}.dart ·
│           │                        repositories/employee_repository.dart ·
│           │                        usecases/{get_employees,get_employee,create_employee,update_employee,delete_employee}.dart
│           ├── data/                models/{employee_model,employee_draft_model}.dart · datasources/employee_remote_data_source.dart ·
│           │                        repositories/employee_repository_impl.dart
│           └── presentation/        bloc/{employee_list,employee_detail,employee_form}/ ·
│                                    pages/{employee_list_page,employee_detail_page,employee_form_page}.dart ·
│                                    widgets/{employee_card,employee_table,long_service_badge,status_chip,employee_filters,search_field,load_more_footer}.dart
└── test/                            mirrors lib/ + test/architecture/ + integration_test/
```

### 4.2 Refinements, and why

| Change | Reason |
|---|---|
| `config/*.json` + `--dart-define-from-file` | Per-platform base URLs without hard-coding (NFR-09, [PLATFORM_CONFIGURATION.md](PLATFORM_CONFIGURATION.md)). |
| `app.dart` | Keeps `main.dart` to bootstrapping. Hosts the app-scoped `AuthBloc`. |
| `core/routing` (go_router) | Web needs URL-addressable routes, deep links and refresh (FF-15), plus a central auth redirect. go_router is maintained by the Flutter team. |
| `core/session` | A 401 detected in a Dio interceptor must reach `AuthBloc` without the network layer importing presentation code. A small `SessionExpiryNotifier` stream decouples them. |
| `core/pagination` | `Page<T>` is shared by employees and departments, so it is not duplicated per feature. |
| `core/widgets`, `core/theme` | The design system (tokens, `AppTheme`) and the shared component library (buttons, fields, cards, chips, dialogs, skeletons, illustrated empty/loading/error states, `ResponsiveScaffold`, the animated items sliver) are reused by every feature (UI redesign, 2026-12-02). |
| `departments` presentation = one `DepartmentOptionsBloc` | Flutter consumes departments read-only (A8). The complete list is loaded once per employees shell and shared by filter and form, which avoids duplicate calls (rule 11). |
| `session_store` abstraction with `secure_*` and `browser_*` | Mobile keeps a bearer token in secure storage. Web relies on an HttpOnly cookie and stores no token (ADR-003). `BrowserSessionStore` has no token-writing method. The web auth repository rejects token responses with `ConfigurationFailure` (SECURITY_DESIGN §2.4). |

### 4.3 Layer contracts

- **Domain** (pure Dart). `Employee` (Equatable) holds `id, code, firstName, lastName, email, phone?, designation, DepartmentRef department, DateTime joiningDate (date-only), EmploymentStatus status, int yearsOfService, bool isHighlighted`. `yearsOfService` and `isHighlighted` are **server-provided facts**, never computed.
- **Use cases** are single-method callable classes (`call(params)`) returning `Future<Result<T>>`. They depend only on repository interfaces.
- **Complete department list (TR6)**: `DepartmentRepository.getAll()` returns **every** department. `DepartmentRemoteDataSource.fetchAll()` requests `GET /departments?per_page=100&sort=name&page=n` for n = 1, 2, … until `current_page >= last_page`, then merges and de-duplicates by `id`. A hard cap of 20 pages returns `DepartmentListTooLargeFailure` instead of truncating. The paging loop lives in the data layer, so Domain and BLoC only see a complete list.
- **Data**: `EmployeeModel.fromJson` → `toEntity()`. `EmployeeDraftModel.fromEntity` → `toJson()`. The remote data source throws typed `AppException`s produced by `ApiErrorMapper`. The repository implementation catches them and returns `Result.failure(Failure)`.
- **Presentation**: BLoCs call use cases only. Widgets read state and dispatch events. Widgets contain no conditionals beyond "how to render this state".

### 4.4 State management and BLoC lifecycle

| BLoC | Scope | Created | Disposed |
|---|---|---|---|
| `AuthBloc` | App | Once in `app.dart` via `BlocProvider` | App exit |
| `LoginBloc` | Login page | `BlocProvider(create: (_) => sl<LoginBloc>())` | Page pop (auto `close()`) |
| `DepartmentOptionsBloc` | Employees route shell | go_router `ShellRoute` | Leaving the shell |
| `EmployeeListBloc` | List page | Page | Page disposed |
| `EmployeeDetailBloc` | Detail page | Page | Page disposed |
| `EmployeeFormBloc` | Create/edit page | Page | Page disposed |

All BLoCs are registered in get_it as **factories**. Only the widget tree owns instances, so `BlocProvider` closes them automatically. There are no singleton BLoCs in get_it.

`EmployeeListState` (immutable, Equatable, `copyWith`):

```text
status: initial | loading | success | empty | failure
items: List<Employee>
query: EmployeeQuery (search, status, departmentId, highlightedOnly, sort)
meta: PageMeta? (currentPage, lastPage, total)
isLoadingMore: bool
loadMoreFailure: Failure?
failure: Failure?
hasReachedEnd: bool (derived)
```

Events and concurrency (`bloc_concurrency`):

| Event | Transformer | Behaviour |
|---|---|---|
| `EmployeeListStarted` / `Refreshed` | `restartable` | Load page 1 with the current query |
| `SearchChanged(text)` | debounce 350 ms + `restartable` | Reset to page 1 |
| `FiltersChanged(…)` / `FiltersCleared` | `restartable` | Reset to page 1 |
| `NextPageRequested` | `droppable` | Ignored while loading or at the end |

After create, edit or delete, the detail and form pages `pop` with a result. The list page dispatches `Refreshed`. BLoCs are not coupled to each other.

### 4.5 Networking and error flow

```mermaid
flowchart LR
    UI[Widget] -->|event| B[BLoC] -->|call| UC[UseCase] --> R[RepositoryImpl] --> DS[RemoteDataSource] --> Dio
    Dio -->|DioException| M[ApiErrorMapper] -->|AppException| R
    R -->|Result.failure| UC --> B -->|state.failure| UI
    Dio -->|401| U[UnauthorizedInterceptor] --> N[SessionExpiryNotifier] --> AB[AuthBloc] -->|Unauthenticated| Router
```

| HTTP / transport | AppException | Failure |
|---|---|---|
| No connection, DNS, timeout | `NetworkException` / `TimeoutException` | `NetworkFailure` |
| 401 | `UnauthorizedException` | `UnauthorizedFailure` (the session is also cleared) |
| 403 | `ForbiddenException` | `ForbiddenFailure` |
| 404 | `NotFoundException` | `NotFoundFailure` |
| 409 | `ConflictException(code)` | `ConflictFailure` |
| 422 | `ValidationException(fieldErrors)` | `ValidationFailure(fieldErrors)` |
| 429 | `RateLimitedException(retryAfter)` | `RateLimitedFailure` |
| 5xx, unparseable | `ServerException` | `ServerFailure` |
| Web login response contains a `token` | (raised in the web auth repository) | `ConfigurationFailure` (token discarded, never stored) |
| Department list exceeds the 20-page cap | (raised in `DepartmentRemoteDataSource.fetchAll`) | `DepartmentListTooLargeFailure` (no truncated list) |

### 4.6 Dependency injection (frontend)

`core/di/injection_container.dart` is the single composition root. It contains one `Future<void> configureDependencies(AppConfig)` with a section per feature.

| Registration | Lifetime |
|---|---|
| `AppConfig`, `SessionExpiryNotifier`, `Dio`, `SessionStore` (secure or browser, chosen by `kIsWeb`) | lazy singleton |
| Remote data sources, repository implementations, use cases | lazy singleton (stateless) |
| BLoCs | factory |

### 4.7 UI design

- **Material 3** with a custom `ThemeExtension<StatusColors>` (`highlightBackground`, `highlightBorder`, `highlightOnBackground`, `inactive`). Light and dark variants are defined, and contrast is checked to WCAG AA.
- **Highlighted employee**: green-tinted surface, 4 dp green leading border, and a badge chip with the `workspace_premium` icon and the text **"More than 5 years"**. `Semantics(label: 'Long-service employee, more than five years')`.
- **Inactive employee**: an "Inactive" chip with the `pause_circle` icon and muted secondary text. Primary text keeps AA contrast.
- **Breakpoints**: compact <600 (cards, filters in a bottom sheet), medium 600–1023 (cards, inline filter bar), expanded ≥1024 (table-style rows with columns, max content width 1280, filter bar on top). Forms are a single column with max width 640.
- **States**: skeleton/progress for loading. An empty state that distinguishes "no employees yet" from "no matches" and offers clear filters. An error view with retry. A load-more footer with retry. A delete confirmation dialog. SnackBars for success.
