# Tests in Kudos

- Unit tests: Swift Testing (`import Testing`, `@Test`, `#expect`) in `kudosTests/{Domain,Data,Presentation}`. New files there need manual pbxproj registration (see SKILL.md).
- UI tests: XCTest in `kudosUITests`, launched with `-UITesting` (in-memory store, no onboarding, splash or confetti). They find elements by fixed accessibility identifiers.
- CI runs both on every push and both are required; a failing UI test is retried once.

## Rules

- One behavior per test, with a readable name.
- `try #require(...)` for preconditions, then `#expect` on the unwrapped value.
- Repeated `testFooA/testFooB` cases become one `@Test(arguments:)`.
- Tests run in parallel: no shared globals; each test builds its own in-memory store or test double. `.serialized` only as a temporary step, with a reason.
- Known failures use `withKnownIssue`, not disabled tests that rot.
- Generate images in code (ImageIO), never commit binary fixtures.
- Async: `await` the work; bridge callbacks with `withCheckedContinuation`, never sleeps.

Sources: [Swift Testing Agent Skill](https://github.com/AvdLee/Swift-Testing-Agent-Skill) by Antoine van der Lee (MIT), review checklist, adapted.
