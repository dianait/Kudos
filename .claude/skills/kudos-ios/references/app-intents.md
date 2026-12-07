# App Intents in Kudos

Today: `AddKudoIntent` ("Add a kudo in Kudos"), `OpenKudoIntent`, `FindKudosIntent`, `CountKudosIntent` ("How many kudos this year in Kudos") and `KudoEntity` (a `struct` mirror of a kudo, an `IndexedEntity` in Spotlight, rebuilt by `KudoSpotlight` each time the app goes to the background; `OpenKudoIntent` is its `OpenIntent`) in `kudos/Intents/`, with their own `en`/`es` strings. Intents can run in the app process and share `KudosStore.appContainer`.

## Rules

- Never make `AccomplishmentEntity` (`@Model`) an `AppEntity`: entities must be `Sendable` structs, like `KudoEntity`.
- In `perform()`, use a `FetchDescriptor` on a fresh `ModelContext` from the shared container; no `@Query`, no services created per call (inject with `@Dependency`, registered once at launch).
- Register every user-facing intent in the `AppShortcutsProvider`; each phrase includes `\(.applicationName)`, and each shortcut has at least one phrase without parameters. Limit: 10 App Shortcuts.
- Helper intents behind widget buttons: `isDiscoverable = false`.
- After an intent changes kudos: `WidgetCenter.shared.reloadAllTimelines()`.
- Dialog text with `LocalizedStringResource`; plurals with inflection, not string concatenation.
- Same validation as the editor (140 characters).
- An intent can fire before the UI exists (cold launch, splash): queue navigation until the root view is ready.
- Kudo entities searchable in Spotlight: `IndexedEntity`. "Open this kudo": `OpenIntent`.

Sources: [App Intents Agent Skill](https://github.com/n0an/App-Intents-Agent-Skill) by Anton Novoselov (MIT), rules adapted.
