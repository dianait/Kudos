# Kudos: review instructions

SwiftUI + SwiftData app, iOS 26, Swift 6 with `SWIFT_STRICT_CONCURRENCY = complete`. Everything is local:
no backend, no analytics. When reviewing a pull request, look first for these project-specific mistakes.

## User data (highest priority)
- Any change to a SwiftData `@Model` (new or renamed attribute, `.externalStorage`, unique constraints)
  must come with a `VersionedSchema` and a `SchemaMigrationPlan`. Without them, existing users lose data.
- Every save in `SwiftDataAccomplishmentRepository` goes through `saveOrRollback()`.
- Backup import is untrusted input: photos must go through `PhotoSanitizer.sanitize`.

## Architecture
- `Domain/` is pure Swift + Foundation/ImageIO: no SwiftUI, no SwiftData imports, no `.localized` calls.
- Business rules go through a use case; view models call the repository directly only for plain fetch/delete.
- Dependencies are injected as protocols from `Dependencies/AppFactory.swift`.

## Concurrency and performance
- View models, use cases and the repository are `@MainActor`. Heavy work (image decode/encode, big file IO)
  runs off-main with `Task.detached` and `Sendable` values (`Data`, not `UIImage`).
- Never `UIImage(data:)` in a view body: use `ImageDownsampler.image(from:maxPixelSize:)`.
- Default argument values are evaluated nonisolated: `func f(x: Mock = Mock())` with a `@MainActor` type
  does not compile. Use an optional and build it in the body.

## Localization and accessibility
- Every new string key goes in BOTH `en.lproj` and `es.lproj` `Localizable.strings`.
- `Copies` and `A11y` use computed properties (`static var x: String { "key".localized }`), never
  `static let`: the app switches language at runtime and `let` freezes it.
- Accessibility identifiers are fixed English literals, never localized (UI tests depend on them).
- New animations respect `accessibilityReduceMotion`; VoiceOver labels include the kudo text.

## Tests and project file
- Unit tests use Swift Testing (`@Test`, `#expect`). Test images are generated in code, never binary fixtures.
- New files under `Domain/`, `Data/`, `Dependencies/`, `Presentation/Error`, `Presentation/Utilities/Confetti`,
  the `kudos/` root and the whole `kudosTests` target must be registered in `project.pbxproj`
  (the other folders are synchronized groups). Flag a new file there that the project does not reference.

## Not worth flagging
Formatting and naming nits, or "consider adding a comment". Report bugs and broken rules above.
