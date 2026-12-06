---
name: kudos-ios
description: Conventions and workflow for the Kudos iOS app (github.com/dianait/Kudos) - SwiftUI + SwiftData with iCloud, Clean Architecture/MVVM, iOS 26, Swift 6. Use before changing any Swift, pbxproj, localization or test file, when auditing or adding features, and before a TestFlight or App Store release.
---

# Kudos iOS

Personal achievements app ("kudos" as sticky notes). Everything is local: no backend, no analytics. Reply to Diana in Spanish; code, commits and comments in English.

## Topic rules (read the one that applies before writing code)

Short, Kudos-only rules distilled from public agent skills (credited in each file):

| Working on | Read |
|---|---|
| `@Model`, schema, queries, iCloud | [references/swiftdata.md](references/swiftdata.md) |
| async/await, actors, Sendable, warnings | [references/concurrency.md](references/concurrency.md) |
| SwiftUI views, state, animation, performance | [references/swiftui.md](references/swiftui.md) |
| VoiceOver, Dynamic Type, contrast | [references/accessibility.md](references/accessibility.md) |
| Unit and UI tests | [references/testing.md](references/testing.md) |
| Siri, Shortcuts, widgets, Spotlight | [references/app-intents.md](references/app-intents.md) |
| TestFlight, App Review, store listing | [references/release.md](references/release.md) |

## Without Xcode (Windows)

On a machine without Xcode nothing can be compiled or run locally. Therefore:

- Read the surrounding code and existing APIs before writing Swift; do not guess signatures.
- Proof comes from CI: `.github/workflows/tests.yml` runs `kudosTests` and `kudosUITests` on a macOS runner on every push to `main` and every PR. Push the branch and check the run (`gh run list`, `gh run view --log-failed`) when `gh` is available.
- CI runs on every branch push. Without `gh`, read results through the public API (no auth, 60 requests/hour per IP: poll every 3+ minutes, never in tight loops): `curl -s https://api.github.com/repos/dianait/Kudos/commits/<sha>/check-runs` for status, then `.../check-runs/<id>/annotations` for compiler errors and failed tests (the workflow emits them as annotations from the log and the xcresult summary). A run takes ~6 min for unit tests, up to ~30 for UI tests.
- Swift 6 gotcha seen in CI: default argument values are evaluated nonisolated, so `func makeSUT(mock: Mock = Mock())` with a `@MainActor` mock does not compile; use `Mock? = nil` and build it in the body.
- UI tests (`-UITesting` launch arg): onboarding is skipped and confetti is disabled (its `repeatForever` animation keeps the app from going idle and hangs XCUITest). The UI test job is `continue-on-error` because hosted simulators fail to launch the app intermittently; ask Diana to run UI tests on her Mac before trusting them.
- Always tell Diana what has NOT been verified on device (UI feel, VoiceOver, camera, real-data migration).
- Never do a SwiftData schema change (new/renamed attribute, `.externalStorage`, migration) without a `VersionedSchema` + `SchemaMigrationPlan` and Diana's explicit OK: it touches real user data.

## Xcode project (objectVersion 70) - which files need pbxproj edits

Folders that are `PBXFileSystemSynchronizedRootGroup` pick up new files automatically:
`Presentation/{Main,Carousel,Stickies,Settings,Onboarding,AboutMe}`, `Presentation/Utilities/{Constants,Helpers,Localization}`, and the whole `kudosUITests` target.

Everything else is a classic `PBXGroup` and a new file must be registered by hand in `kudos.xcodeproj/project.pbxproj`:
`kudos/` root (e.g. Info.plist, PrivacyInfo.xcprivacy), `Domain/**`, `Data/**`, `Dependencies/`, `Presentation/Error`, `Presentation/Utilities/Confetti`, and the whole `kudosTests` target.

Manual registration = 4 edits: a `PBXBuildFile` (`... in Sources` or `in Resources`), a `PBXFileReference`, the file in its group's `children`, and the build file in the right target's Sources/Resources phase. Use unique 24-hex IDs that do not collide (grep first). Check the target: app files go in the `kudos` target, test files in `kudosTests`.

Prefer placing a new Presentation file in a synced folder when it belongs there.

## Architecture rules

- `Domain/` (Models, Protocols, `useCases/`, Utilities/Validators): pure Swift + Foundation/ImageIO. No SwiftUI, no SwiftData. Known debt: `ValidationError` calls `.localized` (Presentation) - do not add more.
- `Data/`: `AccomplishmentEntity` (`@Model`) and `SwiftDataAccomplishmentRepository`. Every save goes through `saveOrRollback()`.
- `Presentation/`: views + `@Observable @MainActor` view models. `MainViewModel` calls the repository directly for plain fetch/delete; anything with business rules goes through a use case.
- DI lives in `Dependencies/AppFactory.swift`; inject protocols.
- Swift 6 with `SWIFT_STRICT_CONCURRENCY = complete`: view models, use cases and repository are `@MainActor`. Heavy work (image decode/encode, big file IO) goes off-main via `Task.detached` with `Sendable` values (`Data`, not `UIImage`).

## Images

- Display: `ImageDownsampler.image(from:maxPixelSize:)` (async, off-main, ImageIO thumbnail). Never `UIImage(data:)` in a view body.
- Camera: `CameraHelpers.compressImage` resizes to 2048 px, then lowers JPEG quality.
- Untrusted input (backup import): `PhotoSanitizer.sanitize` - checks declared size before decoding, downsamples, re-encodes JPEG (strips metadata).

## Localization and accessibility

- Strings: `Presentation/Utilities/Localization/{en,es}.lproj/Localizable.strings`. Add every key to BOTH files.
- Access via `Copies` and `A11y` enums using computed properties: `static var x: String { "key".localized }`. Never `static let` (it freezes the language; the app switches language at runtime via `LocalizationManager`).
- Accessibility identifiers are fixed English literals (not localized) - UI tests depend on them.
- Respect `@Environment(\.accessibilityReduceMotion)` for any new animation; VoiceOver labels must include the kudo text.

## Tests

- Unit tests use Swift Testing (`import Testing`, `@Test`, `#expect`) under `kudosTests/{Domain,Data,Presentation}`; remember these need manual pbxproj registration.
- Generate test images in code (ImageIO `CGImageDestination`), never commit binary fixtures.
- UI tests in `kudosUITests` find elements by the fixed accessibility identifiers.

## Git workflow

- One commit per fix, imperative English subject, body explaining why.
- Work on a branch, never commit to `main` directly. Push/PR only when Diana says so.
- If `gh` is missing, push and open `https://github.com/dianait/Kudos/compare/main...<branch>?expand=1` with the PR body copied to the clipboard (`clip.exe`).
- Git Bash `sed` eats backslashes in replacements (breaks Swift `\(` interpolation and `\.keyPath`): use the Edit tool for Swift edits.

## Backlog

Open issues on GitHub are the backlog: https://github.com/dianait/Kudos/issues

## Releases

See [references/release.md](references/release.md). In short: TestFlight and App Review run from GitHub Actions; raise the version after every App Store release; no emoji in What's New.
