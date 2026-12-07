# Kudos – Build optimization plan (Phase 1, recommend-only)

Date: 2026-12-06. Analysis done on Windows: **no local benchmark could be run** (no `xcodebuild`).
Evidence = project file audit + CI step timings from the GitHub API (public). Nothing has been changed.

## Context
- Project: `kudos.xcodeproj` (no workspace, **no SPM packages**, no CocoaPods, no run-script phases)
- Targets: `kudos` (90 Swift files, ~6.5k lines), `KudosWidgetExtension` (1 file + shared files), `kudosTests` (23), `kudosUITests` (2)
- Schemes: `kudos`, `kudosTests`, `kudosUITests` – all `parallelizeBuildables = YES`, `buildImplicitDependencies = YES`

## Measured evidence: CI "Build for testing" (macos-26 runner, clean, no cache)
| Run | Build for testing |
|---|---|
| feature/chips-and-wrapped | 440 s |
| main | 467 s |
| test-script-worktrees | 421 s |
| main | 521 s |
| appstore-script | 510 s |
| main | 224 s |
| dianait-patch-1 | 475 s |

Median ≈ 467 s, min–max 224–521 s → **high variance** (spread > 20 % of median, mostly runner noise).
For a 6.5k-line app 7–8 min is a lot; the build log (with no timing summary) is only in the authenticated artifact, so the cause is **unknown yet**.
Local (Mac) clean/incremental times: **not measured**.

## Build settings audit
### Debug
- [x] `SWIFT_COMPILATION_MODE`: unset → singlefile
- [x] `SWIFT_OPTIMIZATION_LEVEL`: `-Onone`
- [x] `GCC_OPTIMIZATION_LEVEL`: `0`
- [x] `ONLY_ACTIVE_ARCH`: `YES`
- [x] `DEBUG_INFORMATION_FORMAT`: `dwarf`
- [x] `ENABLE_TESTABILITY`: `YES`
- [x] `SWIFT_ACTIVE_COMPILATION_CONDITIONS`: `DEBUG $(inherited)`
- [ ] `EAGER_LINKING`: unset (recommended: `YES`)
### Release
- [x] `SWIFT_COMPILATION_MODE`: `wholemodule`
- [x] `SWIFT_OPTIMIZATION_LEVEL`: unset → `-O`
- [x] `GCC_OPTIMIZATION_LEVEL`: unset → `s`
- [x] `ONLY_ACTIVE_ARCH`: unset → `NO`
- [x] `DEBUG_INFORMATION_FORMAT`: `dwarf-with-dsym`
- [x] `ENABLE_TESTABILITY`: unset → `NO`
### General
- [ ] `COMPILATION_CACHE_ENABLE_CACHING`: unset (recommended: `YES`)
- [x] `SWIFT_USE_INTEGRATED_DRIVER`: default `YES`
- [x] `CLANG_ENABLE_MODULES`: `YES`
### Cross-target consistency
- [x] Optimization/compilation-mode settings only at project level; targets don't override them
- [x] No `OTHER_SWIFT_FLAGS` drift

The project is already well configured. The big unknown is *where* CI spends its 7–8 min.

## Prioritized recommendations

### 1. Get the evidence (blocking for everything else) — risk: low
- **A (preferred): on Diana's Mac**, from the repo:
  ```
  python3 .agents/skills/xcode-build-orchestrator/scripts/benchmark_builds.py --project kudos.xcodeproj --scheme kudos --configuration Debug --destination "platform=iOS Simulator,name=iPhone 17" --output-dir .build-benchmark
  python3 .agents/skills/xcode-build-orchestrator/scripts/diagnose_compilation.py --project kudos.xcodeproj --scheme kudos --configuration Debug --destination "platform=iOS Simulator,name=iPhone 17" --threshold 100 --output-dir .build-benchmark
  ```
- **B: in CI**, add `-showBuildTimingSummary` to the `build-for-testing` call in `tests.yml` and print the summary as a `::notice::` annotation, so every run shows which phase (SwiftCompile, ExtractAppIntentsMetadata, CompileAssetCatalog, macro expansion…) dominates. Optionally a `workflow_dispatch` job that runs the two scripts above.
- Impact: no wait-time improvement by itself; it decides which of 2–5 are worth doing.
- Files: none (A) / `.github/workflows/tests.yml` (B).

### 2. CI: persistent compilation cache — risk: medium
`COMPILATION_CACHE_ENABLE_CACHING = YES` + `actions/cache` of the compilation cache / DerivedData keyed on Xcode version + `Package.resolved`-free project hash.
- Impact: "Impact on wait time is uncertain — re-benchmark after applying to confirm." On every push CI builds from zero today, so this is the change with the largest *potential* win for CI (most pushes touch few files).
- Files: `project.pbxproj` (or per-user setting locally), `tests.yml`.
- Risk: stale cache after Xcode upgrades → key on `xcodebuild -version`.

### 3. `COMPILATION_CACHE_ENABLE_CACHING = YES` locally — risk: low
- Impact: "Measured 5-14% faster clean builds across tested projects. The benefit compounds in real workflows where the cache persists between builds -- branch switching, pulling changes, and CI with persistent DerivedData." Relevant because Diana works with several worktrees.
- Can be set only in per-user settings if she prefers not to commit it.

### 4. CI: check whether the second `build-for-testing` (kudosTests after kudosUITests) recompiles the app — risk: low
The loop builds two schemes into the same DerivedData. If the timing summary shows the app compiled twice, build both test targets in one invocation (one scheme or test plan that contains both).
- Impact: "Impact on wait time is uncertain -- re-benchmark after applying to confirm." Could be up to half the build step if it rebuilds.

### 5. `EAGER_LINKING = YES` (Debug) — risk: low
- Impact: "Impact on wait time is uncertain -- re-benchmark after applying to confirm." Small app with 1 main module: likely ≤ 1–2 s.

### 6. Type-checking hotspots — only if (1) shows SwiftCompile on the critical path — risk: low
Candidates by size: `Stickies/StickiesViewOverview.swift` (421 lines), `Carousel/CarouselView.swift` (329), `Carousel/AccomplishmentDetailView.swift` (258), `Settings/SettingsView.swift` (222). Split large `body` / closures into typed subviews where `-warn-long-function-bodies` flags them.
- Impact: "Reduces parallel compile work but is unlikely to reduce your build wait time because other tasks take equally long" — until measured.

Not applicable: SPM analysis (no packages), run-script guards (no scripts), CocoaPods.

## Approval checklist
- [ ] 1A – Diana runs the benchmark + diagnostics on her Mac
- [x] 1B – Timing summary in CI (`tests.yml`) — commit f0128df, branch `build-optimizations`
- [ ] 2 – Persistent compilation cache in CI
- [x] 3 – `COMPILATION_CACHE_ENABLE_CACHING = YES` (Debug + Release, project level) — commit f17b99e
- [ ] 4 – Single build-for-testing invocation (after 1 confirms the double build)
- [x] 5 – `EAGER_LINKING = YES` (Debug, project level) — commit 0d4f538
- [ ] 6 – Type-checking hotspot fixes (after diagnostics)

## Status / next steps (2026-12-06)
Branch `build-optimizations` (not pushed yet): 1B, 3 and 5 applied, unverified until CI runs.

**When the data is in** (first CI run of the branch, or Diana's Mac benchmark):
1. Read the two `Build timing: <scheme> (Ns wall clock)` notice annotations:
   `curl -s https://api.github.com/repos/dianait/Kudos/commits/<sha>/check-runs` → `.../check-runs/<id>/annotations`.
   Compare wall clock with the baseline above (median 467 s, range 224–521 s); only call it an improvement if it falls below 224 s.
2. **Item 4 (double build)**: if `kudosTests` shows a large wall clock / many `SwiftCompile` tasks after `kudosUITests`, the app is being rebuilt → build both test targets in one `build-for-testing` call (a scheme or test plan with both test targets). Keep in mind the existing comment: kudosTests must come last because it embeds `kudosTests.xctest` in the app's PlugIns.
3. **Item 2 (CI cache)**: if `SwiftCompile`/`SwiftEmitModule` dominate, add `actions/cache` for the compilation cache (and/or `DerivedData`), key = `xcodebuild -version` + hash of `kudos.xcodeproj/project.pbxproj`, restore-keys on the Xcode version. Re-measure on a second push of the same branch (the first one only fills the cache).
4. If `ExtractAppIntentsMetadata` or `CompileAssetCatalog` dominate instead: report as Xcode behavior; nothing repo-local to do (except maybe shrinking the 1.4 MB `KUDOS-APP.png`).
5. Item 6 only if diagnostics on the Mac show type-checking hotspots.

## Data from the first CI run with the timing summary (PR #105, merged 2026-12-06)
| Scheme | Wall clock | Top phases |
|---|---|---|
| kudosUITests (first, cold) | 246 s | CompileAssetCatalogVariant 63 s, SwiftDriver 31 s, SwiftCompile 17 s, GenerateAssetSymbols 5 s |
| kudosTests (second) | 19 s | SwiftCompile 12 s (test target only) |

Task sum for kudosUITests ≈ 130 s < 246 s wall clock: ~2 min is fixed overhead outside the listed tasks (cold build description / dependency scanning on a fresh runner).

### Decisions
- **Item 4 – double build: NOT needed.** The second scheme takes 19 s and only compiles the test target; the app is not rebuilt.
- **Item 2 – CI compilation cache: NOT worth it in its planned form.** Swift compilation is ~17 s of 246 s; caching it saves seconds. The serial bottleneck is the asset catalog (63 s), which the compilation cache does not cover.
- **Possible follow-ups (not done, would need their own measurement):**
  - Cache the whole `DerivedData` in CI (skips asset catalog and the cold overhead when nothing changed there). Restoring a few hundred MB also costs time; only worth trying if CI wait time becomes a real pain.
  - Shrink the asset catalog: #66 (onboarding art without text) would remove the 4 `_en` copies, ~2 MB of 5.6 MB.
