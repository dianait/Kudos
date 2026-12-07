# Scripts

Run them from anywhere; they find the repo themselves. To use a specific Xcode, prefix with
`DEVELOPER_DIR=/Applications/Xcode-xx.app/Contents/Developer`.

| Script | What it does |
|---|---|
| `scripts/testflight.sh` | Unit tests → next build number (highest of the project and App Store Connect, + 1) → archive → upload to TestFlight |
| `scripts/appstore.sh notes.txt` | Newest TestFlight build of the current version → "What's New" from `notes.txt` → App Review. Goes live once Apple approves it |
| `scripts/lint.sh` | Kudos guardrails (`.swiftlint.yml`), same as the Lint check on every push. Needs `brew install swiftlint` (or Docker) |
| `scripts/check-project.sh` | Every Swift file outside the synchronized folders is compiled by a target (registered in `project.pbxproj`). Part of the Lint check |
| `scripts/check-strings.sh` | Every localization key in English and Spanish, no duplicates, every key used in code defined. Part of the Lint check |
| `scripts/test.sh` | Unit tests (`kudosTests`) on the newest iPhone simulator. `SIMULATOR="iPhone 17"` to pick one. Worktree-friendly: see below |
| `scripts/bump-build.sh [n]` | Build number of every target: highest + 1, or exactly `n` |
| `scripts/set-version.sh x.y[.z]` | Version (`MARKETING_VERSION`) of every target |
| `scripts/install-device.sh` | Build, install and open the app on your iPhone. With more than one paired iPhone, it lists them: rerun with `DEVICE_ID=<udid>` |

Build output goes to `build/` (ignored by git).

## Tests from several worktrees at once

`scripts/test.sh` can run in several git worktrees at the same time (for example, one coding agent per branch)
without the builds or the simulators getting in each other's way:

- Each checkout builds into its own `build/`, so they never share DerivedData.
- In a linked worktree, the first run starts from an APFS clone of the main checkout's
  `build/DerivedData-tests` (instant and takes no extra disk until files change), so resolved
  Swift packages and cached modules are reused instead of rebuilt. Run the tests once in the main checkout for this to kick in.
- Each linked worktree gets its own simulator, `Kudos-<folder name>`, created on the first run.
  Delete it when you remove the worktree: `xcrun simctl delete "Kudos-<folder name>"`.

```sh
git worktree add ../Kudos-fix-x -b fix-x
cd ../Kudos-fix-x && scripts/test.sh
```

## Shipping a TestFlight build

**After every App Store release, raise the version before the next TestFlight build.** Once Apple approves a
version, App Store Connect takes no more builds for it. `testflight.sh` checks this first and stops with the
number to use.

```sh
scripts/set-version.sh 1.11     # after each App Store release (and whenever the version changes)
git commit -am "Version 1.11"
scripts/testflight.sh           # --skip-tests, --no-bump
git commit -am "Build 3"        # the script prints the exact line
```

`testflight.sh` refuses to run with uncommitted changes, so every upload matches a commit.
The build number is one more than the highest of the project and of the builds already in App Store Connect,
so builds from the Mac and from CI never clash.

### From GitHub, without the Mac

The **TestFlight** workflow (Actions tab → TestFlight → Run workflow) does the same on a GitHub Mac runner,
from `main`, without running the tests again (`main` only gets code through PRs whose Tests check passed).
It doesn't commit the build number. It needs three repository secrets from the API key below:
`ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8` (the whole `.p8` file, `BEGIN`/`END` lines included).
Xcode creates a development certificate on every run; the workflow revokes it at the end.

The **App Store** workflow (Actions tab → App Store → Run workflow, with the "What’s New" text) sends the newest
TestFlight build of the current version to App Review, like `appstore.sh`. If that build is still processing, it waits.

Each TestFlight build is tagged `build/N` on the commit it was made from, and sending to review creates
the tag `vX.Y` on that same commit plus a GitHub release with the What’s New text.
After the upload, App Store Connect processes the build for a while before it shows in TestFlight.

## Publishing on the App Store

```sh
scripts/appstore.sh notes.txt   # notes.txt: the "What's New" text
```

Takes the newest processed TestFlight build of the version in the project, creates that version in App Store Connect (or reuses it), sets "What's New" in every language, asks before sending it to App Review, and releases it as soon as Apple approves it.

If Apple asks for something new (for example a new age rating question), the script stops with Apple's message: answer it in App Store Connect and run it again.

## One-time setup: App Store Connect API key

The upload signs in with an API key, so no password or 2FA prompt.

1. [App Store Connect](https://appstoreconnect.apple.com) → **Users and Access** → **Integrations** → **App Store Connect API** → **Team Keys** → **+**.
2. Name it (e.g. `Kudos uploads`), role **Admin** (cloud signing needs it; App Manager fails with "Cloud signing permission error"), **Generate**.
3. **Download** the `AuthKey_XXXXXXXXXX.p8`. Apple lets you download it only once.
4. Move it out of Downloads:
   ```sh
   mkdir -p ~/.appstoreconnect/private_keys
   mv ~/Downloads/AuthKey_*.p8 ~/.appstoreconnect/private_keys/
   chmod 600 ~/.appstoreconnect/private_keys/AuthKey_*.p8
   ```
5. Add to `~/.zshrc` (Key ID is in the key's row, Issuer ID above the table):
   ```sh
   export ASC_KEY_ID=XXXXXXXXXX
   export ASC_ISSUER_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
   export ASC_KEY_PATH=~/.appstoreconnect/private_keys/AuthKey_XXXXXXXXXX.p8
   ```

Never commit the `.p8`: anyone with it can upload builds to your account.
