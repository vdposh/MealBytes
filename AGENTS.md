# MealBytes project instructions

## Project overview

- MealBytes is an iOS nutrition diary built with SwiftUI and the MVVM pattern.
- The app entry point is `MealBytes/MealBytesApp.swift`. It creates the shared login, diary, profile, and theme state and passes it into the view hierarchy.
- Main screens live under `MealBytes/View`: login and registration, diary and food search, goals, profile/settings, and shared UI components under `Utills` (keep this existing directory spelling).
- View models use Swift Observation (`@Observable`) and are usually stored by the app or view with `@State`, then observed by views with `@Bindable`.
- Firebase Auth and Cloud Firestore implementations live under `MealBytes/NetworkManager/Firebase`. FatSecret API models and requests live under `MealBytes/NetworkManager/API/FatSecretAPI`.
- Shared data models are under `MealBytes/NetworkManager/Firebase/Models`; app errors and reusable extensions have their own top-level directories.
- The Xcode project uses a synchronized `MealBytes` root group, so new source files under that directory are included by the project structure.

## Architecture and state

- Keep view layout and presentation in SwiftUI views. Put data loading, persistence, calculations, selection state, and mutations in the relevant view model.
- Keep small helpers for derived state, such as selection counts and computed bindings, in the relevant view model's `// MARK: - UI Helper` section.
- Follow existing dependency injection patterns: view models commonly depend on protocols such as `FirebaseFirestoreProtocol`, `FirebaseAuthProtocol`, and `FatSecretManagerProtocol`.
- Preserve optimistic UI updates where an existing flow updates observable state before or alongside a Firestore write. Keep failures logged with the existing `Logger` categories and avoid silently changing the persistence contract.
- Add a user-facing alert for a caught error only when the user explicitly requests it. This includes alerts triggered through presentation state set in a `catch` block.
- Use `@MainActor` only on declarations that require main-actor isolation. When async code outside the main actor updates observable UI state, use `await MainActor.run { ... }` and limit the block to the state updates that require it.
- Do not introduce unstructured tasks without a clear lifecycle or cancellation need.
- Keep Firestore serialization compatible with the existing Codable models and document paths. Changes to persisted fields or keys need backward-compatibility consideration.
- Dates in the diary represent calendar days. Use the app's calendar-aware helpers and preserve the selected day when moving or editing meal entries.

## SwiftUI conventions

- Preserve the existing file and folder organization: screen, screen sections, view models, models, and reusable components are separated by feature.
- Write fixed navigation titles, control labels, and other UI text as string literals directly at the SwiftUI call site, for example `Picker("Goal Source", selection: ...)`. Keep data-driven display names, such as `IntakeSource.title`, on the types they describe.
- Keep user-facing strings in English to match the current UI unless the user asks for localization or a language change.
- Keep user-facing error titles and messages in their owning error types, such as `AuthError` or `AppError`, and reuse them in views and view models. Use `AppError.genericAlertTitle` for the generic error title and `AuthError.unknownError` for generic authentication failures.
- Read `message` for display when the error is typed as `AuthError` or `AppError`. In both types, implement `LocalizedError.errorDescription` using `message` so `localizedDescription` returns the same text through `Error`.
- Reuse shared components and extensions where the project already provides the same behavior; avoid duplicating formatting, nutrient conversion, colors, and toolbar styling.
- Keep view models observable and avoid putting transient view-only presentation state in shared models unless multiple components need to read or update it.
- Do not change visual behavior outside the requested feature. In particular, preserve existing navigation, sheets, swipe actions, context menus, animations, and accessibility affordances when editing a screen.

## Edit mode reference

- `MealBytes/View/Diary/SearchView/SearchView.swift` is the reference implementation for edit mode behavior.
- It owns `@State private var editModeState: EditMode`, passes it through `\.editMode`, reacts to changes, and switches between distinct viewing and editing toolbars.
- `SearchViewContent.swift` binds list selection to the view model, adapts rows while editing, and disables reordering where appropriate. `SearchViewModel.swift` owns selected IDs, select-all state, and bulk-operation state.
- When implementing edit mode in another screen, study and follow this full pattern: state ownership, environment propagation, selection binding, toolbar replacement, select-all behavior, exit/cancel cleanup, and which row actions are available in each mode. Do not implement only a toolbar button while leaving the list and other controls in viewing mode.
- Keep selection IDs aligned with the identity used by the displayed data, and clear or reconcile selections when the data set or selected date changes.

## API keys and sensitive configuration

- Never print, copy into documentation, or commit credential values from `TokenManager.swift`, `GoogleService-Info.plist`, or other configuration files.
- Treat API secrets and Firebase configuration as sensitive. If credential handling must change, move secrets to an appropriate local/build configuration mechanism and preserve the app's expected setup; do not expose secret values in logs, examples, or generated files.

## Change workflow

- Read the target view, its view model, related shared components, and the relevant persistence/API protocol before changing behavior.
- Keep changes scoped to the requested feature and preserve existing naming and formatting conventions.
- Preserve existing indentation on blank lines when editing Swift files. Match nearby blank lines when adding new ones, and avoid unrelated whitespace-only changes.
- Never create commits or push changes independently. Commit or push only when the user explicitly requests or authorizes that specific action.
- No automated test target or test source files are present in the current project inventory. Do not add tests unless requested. If the user asks for verification, use the project scheme `MealBytes` and report exactly what was run.
- Do not build MealBytes for iOS Simulator.
- Do not modify generated Xcode data, user-specific workspace state, or unrelated assets as part of routine feature work.
