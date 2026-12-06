# SwiftUI in Kudos

Kudos uses MVVM on purpose: `@Observable @MainActor` view models, views stay thin. Ignore advice to drop view models ("MV over MVVM").

## State and identity

- `@State` and `@FocusState` are `private`. With `@Observable`, own it with `@State`, pass it plainly, use `@Bindable` when a child needs bindings. No `ObservableObject`/`@StateObject` in new code.
- Don't copy a value the parent can change into `@State`; if it is a one-time seed, say so in a comment.
- `ForEach` uses stable ids (the kudo `id`), never `.indices` or `\.offset`.
- `.animation(_:value:)` always with `value`.
- `@Entry`/environment defaults are stable values, not `Date()` or `UUID()`.

## Performance

- Never decode images in `body`: `ImageDownsampler.image(from:maxPixelSize:)` (async, off-main).
- Heavy derived data is computed once and cached, not per frame (see `CarouselCatalogCache`).
- Signposts (`KudosStore.signposter`) mark open store, fetch and photo decode; measure with Instruments on a real iPhone, with the `-PerformanceSeed` launch argument for 500 kudos.
- Keep large views (`WrappedView`, `CarouselView`, `MainView`) split into small subviews so a state change redraws only what changed.

## Motion

Every new animation has a `@Environment(\.accessibilityReduceMotion)` path (see `SplashView`). No `repeatForever` while UI tests run (`-UITesting` disables confetti and the splash).

## Previews

Self-contained mock data, no live store or network.

Sources: [SwiftUI Agent Skill](https://github.com/AvdLee/SwiftUI-Agent-Skill) by Antoine van der Lee and [SwiftUI Performance Audit](https://github.com/Dimillian/Skills) by Thomas Ricouard (both MIT), checklists adapted.
