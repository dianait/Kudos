# Swift Concurrency in Kudos

Swift 6 language mode, `SWIFT_STRICT_CONCURRENCY = complete`. View models, use cases and the repository are `@MainActor`.

## How to fix a diagnostic

1. Read the exact diagnostic and the symbol. Check the target's build settings first (language mode, default isolation).
2. Find the isolation boundary: `@MainActor`, an actor, or `nonisolated`.
3. Make the smallest safe change; don't refactor unrelated code in the same PR.

## Rules

- `@MainActor` only for code that is really UI-bound; it is not a blanket fix.
- Shared mutable state goes behind an `actor` (or `@MainActor` if the UI owns it). A `var` captured and mutated in a `@Sendable` closure is a data race, not a warning to silence.
- Heavy work (image decode/encode, big file IO) off the main actor with `Sendable` values (`Data`, not `UIImage`). For a `Task` whose code before the first `await` doesn't need the main actor, prefer `Task { @concurrent in ... }` and hop back with `MainActor.run` for UI state. `Task.detached` only with a reason.
- Prefer structured concurrency (`async let`, task groups) over unstructured tasks.
- `@preconcurrency import`, `@unchecked Sendable` and `nonisolated(unsafe)` need a comment stating the safety invariant and when it can be removed.
- Default argument values are evaluated nonisolated: `func makeSUT(mock: Mock = Mock())` with a `@MainActor` mock doesn't compile; use `Mock? = nil` and build it in the body.

## Callbacks the SDK marks @Sendable but calls synchronously

Some SDK blocks are `@Sendable` although they run synchronously on the caller's thread (e.g. `AVAudioConverter`'s input block). Don't capture mutable vars or non-Sendable values in them: put them in a small box whose `@unchecked Sendable` states that invariant (see `SingleBufferInput` in `OnDeviceDictation.swift`).

Sources: [Swift Concurrency Agent Skill](https://github.com/AvdLee/Swift-Concurrency-Agent-Skill) by Antoine van der Lee (MIT), fast path and smallest-safe-fix rules, adapted.
