# ADR-005: Flutter architecture

| | |
|---|---|
| Status | Proposed — pending human approval |
| Date | 2026-12-01 |
| Decision drivers | Brief §4 rules 1–12, D5, D10, FF-01..FF-15 |

## Context

One Flutter codebase must deliver login, employee CRUD, search, filters and pagination on Android, iOS and Web. The required stack is flutter_bloc, get_it, Dio and Equatable. The architecture must keep the Domain free of Flutter and infrastructure, keep widgets free of logic, and handle every UI state.

## Decision

1. **Feature-first modules** (`auth`, `employees`, `departments`), each with `domain/`, `data/` and `presentation/`. Shared, feature-agnostic code lives in `core/` (config, di, error, network, session, routing, pagination, theme, widgets, utils). See [ARCHITECTURE.md §4](../ARCHITECTURE.md#4-frontend-flutter-347-dart-313).
2. **Domain is pure Dart.** Entities use `equatable`, which is a pure-Dart value-equality helper with no I/O or platform coupling. It is accepted in the Domain because the brief lists it as required and it adds no infrastructure dependency. `core/error` (Failure, Result) and `core/pagination` are also pure Dart, so the Domain may import them.
3. **Errors are values**: repositories return a sealed `Result<T>` (`Success` / `FailureResult`) with a sealed `Failure` hierarchy. No `dartz`/`fpdart` dependency. Exceptions are confined to the data layer.
4. **BLoC everywhere state matters**, with `bloc_concurrency` transformers (`restartable` for search and filters, `droppable` for pagination) and a small in-house debounce transformer. States are immutable (Equatable + `copyWith`).
5. **Lifecycle**: every BLoC is a get_it **factory**. Instances are owned by `BlocProvider` at the narrowest scope (page, shell route or app for `AuthBloc`), so `close()` is automatic. No BLoC is a get_it singleton.
6. **Single composition root**: `core/di/injection_container.dart`. Platform choices (`SecureSessionStore` vs `BrowserSessionStore`, IO vs browser HTTP adapter) are made there with `kIsWeb` and conditional imports. Nothing else checks the platform.
7. **Routing with go_router**: URL-based routes for Web deep links and refresh, a central auth redirect driven by `AuthBloc`, and a `ShellRoute` that scopes `DepartmentOptionsBloc` to the employee screens.
   - Departments are loaded as a **complete list** by `DepartmentRepository.getAll()`. The data source fetches every page (`per_page=100`) up to a 20-page cap that fails explicitly, so the shared `DepartmentOptionsBloc` never shows a truncated dropdown or filter (TR6).
8. **Cross-layer events without coupling**: the network layer reports 401s to `SessionExpiryNotifier` (core), which `AuthBloc` listens to. List refresh after create, edit or delete happens through navigation results, not BLoC-to-BLoC calls.
9. **No business rules in Flutter**: `isHighlighted` and `yearsOfService` are copied from the API. An architecture test forbids date-difference logic in the employees feature.
10. **Environment by `--dart-define-from-file`** with per-platform dev files and a fail-fast `AppConfig`.
11. **Responsive UI** through three breakpoints and a `ResponsiveLayout` helper. Accessibility through non-colour indicators and semantic labels.

## Consequences

**Positive:** the Domain and BLoCs are platform-agnostic and fully unit-testable. Web and mobile differ only in two DI registrations. Features can be read and changed independently.

**Negative:** more files per feature (model + entity + mapper). go_router and bloc_concurrency are two dependencies beyond the mandated set. Both are justified above and maintained by the Flutter team and the bloc maintainers respectively.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Cubits only | Search debounce, restartable filters and droppable pagination are clearer as BLoC event transformers. Cubits remain acceptable for trivial cases, but we use BLoC consistently. |
| `injectable` code generation for get_it | Adds build_runner complexity. A hand-written root is small and reviewable. |
| `dartz` / `fpdart` Either | An extra dependency for one sealed class that Dart 3 expresses natively. |
| Navigator 1.0 with named routes | Weak Web URL and deep-link support, and auth redirects become scattered. |
| `freezed` for states and models | Code generation overhead. Equatable + `copyWith` is enough at this size. |
| Recalculating highlight locally for "instant" UI | Violates BR-8. The device clock and timezone are untrusted. |
