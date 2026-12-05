# Scripts

Run them from anywhere; they find the repo themselves. To use a specific Xcode, prefix with
`DEVELOPER_DIR=/Applications/Xcode-xx.app/Contents/Developer`.

| Script | What it does |
|---|---|
| `scripts/testflight.sh` | Unit tests → build number + 1 → archive → upload to TestFlight |
| `scripts/appstore.sh notes.txt` | Newest TestFlight build of the current version → "What's New" from `notes.txt` → App Review. Goes live once Apple approves it |
| `scripts/test.sh` | Unit tests (`kudosTests`) on the newest iPhone simulator. `SIMULATOR="iPhone 17"` to pick one |
| `scripts/bump-build.sh [n]` | Build number of every target: highest + 1, or exactly `n` |
| `scripts/set-version.sh x.y[.z]` | Version (`MARKETING_VERSION`) of every target |
| `scripts/install-device.sh` | Build, install and open the app on your iPhone. With more than one paired iPhone, it lists them: rerun with `DEVICE_ID=<udid>` |

Build output goes to `build/` (ignored by git).

## Shipping a TestFlight build

```sh
scripts/set-version.sh 1.11     # only when the version changes
git commit -am "Version 1.11"
scripts/testflight.sh           # --skip-tests, --no-bump
git commit -am "Build 3"        # the script prints the exact line
```

`testflight.sh` refuses to run with uncommitted changes, so every upload matches a commit.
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
