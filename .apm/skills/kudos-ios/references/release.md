# Releasing Kudos

App Store id `6756174447`, bundle `dev.dianait.kudosapp`. Store listing: Spanish only for now.

## Flow (no Mac needed)

1. Merge to `main` through PRs (required `Tests` check, auto-merge squash). PRs that only touch `.md` never get the check (`paths-ignore`): an admin merges them.
2. **TestFlight**: Actions → TestFlight → Run workflow (or `POST /repos/dianait/Kudos/actions/workflows/testflight.yml/dispatches {"ref":"main"}`). Build number = highest of project and App Store Connect + 1, not committed. On the Mac: `scripts/testflight.sh`.
3. **App Review**: Actions → App Store → Run workflow with `notes` (What's New) and `build` (the number just uploaded). It waits for that build to finish processing. On the Mac: `scripts/appstore.sh notes.txt [build]`.
4. Apple approves → it goes live automatically.

Secrets `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` are set by Diana in GitHub. Never ask for them in chat.

## Rules learned the hard way

- **After every App Store release, raise the version** (`scripts/set-version.sh x.y`, in a PR) before the next TestFlight build: App Store Connect rejects builds of an approved version. `testflight.sh` checks it first.
- **No emoji in What's New**: Apple rejects them (`INVALID_CHARACTERS`). `appstore.rb` checks first.
- Right after an upload the build takes minutes to appear in App Store Connect: pass the build number to the App Store workflow.
- From April 2027 uploads need the iOS 27 SDK (Xcode 27): issue #124.

## What's New

User-facing changes since the last release, from merged PRs. Benefits, not implementation ("The carousel is smoother", not "memoized the catalog"). 3-6 short lines, plain dashes, Spanish and English. Nothing internal (CI, scripts, tests).

## Store listing (ASO)

Limits: name 30, subtitle 30, promotional text 170 (changes without review), keywords 100 (comma-separated, no spaces, don't repeat words already in name/subtitle), description 4000. Plan per language: add an English listing; keyword ideas: logros, diario, gratitud, autoestima, metas / achievements, journal, gratitude, wins. Screenshots should show current features (Your year, areas, recap).

Sources: [App Store Changelog](https://github.com/Dimillian/Skills) by Thomas Ricouard and [App Store ASO Skill](https://github.com/timbroddin/app-store-aso-skill) by Tim Broddin (both MIT), adapted; the rest is Kudos history.
