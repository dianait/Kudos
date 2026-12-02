#!/usr/bin/env bash
# Tests, bumps the build number, archives and uploads to TestFlight.
#
# Needs an App Store Connect API key (see scripts/README.md):
#   export ASC_KEY_ID=XXXXXXXXXX
#   export ASC_ISSUER_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
#   export ASC_KEY_PATH=~/.appstoreconnect/private_keys/AuthKey_XXXXXXXXXX.p8
#
# Usage: scripts/testflight.sh [--skip-tests] [--no-bump]
source "$(dirname "$0")/common.sh"

RUN_TESTS=1
BUMP=1
for arg in "$@"; do
    case "$arg" in
        --skip-tests) RUN_TESTS=0 ;;
        --no-bump) BUMP=0 ;;
        *) fail "Unknown option: $arg  (use --skip-tests, --no-bump)" ;;
    esac
done

: "${ASC_KEY_ID:?Set ASC_KEY_ID (see scripts/README.md)}"
: "${ASC_ISSUER_ID:?Set ASC_ISSUER_ID (see scripts/README.md)}"
: "${ASC_KEY_PATH:?Set ASC_KEY_PATH (see scripts/README.md)}"
ASC_KEY_PATH="${ASC_KEY_PATH/#\~/$HOME}"
[[ -f "$ASC_KEY_PATH" ]] || fail "API key not found: $ASC_KEY_PATH"

if [[ -n "$(git -C "$ROOT" status --porcelain)" ]]; then
    fail "Uncommitted changes. Commit or stash them first, so the build matches a commit."
fi

[[ $RUN_TESTS == 1 ]] && "$ROOT/scripts/test.sh"
[[ $BUMP == 1 ]] && { step "Build number"; "$ROOT/scripts/bump-build.sh"; }

VERSION="$(current_version)"
BUILD="$(current_build)"
ARCHIVE="$BUILD_DIR/Kudos-$VERSION-$BUILD.xcarchive"
AUTH=(
    -allowProvisioningUpdates
    -authenticationKeyPath "$ASC_KEY_PATH"
    -authenticationKeyID "$ASC_KEY_ID"
    -authenticationKeyIssuerID "$ASC_ISSUER_ID"
)

step "Archiving $VERSION ($BUILD)"
xcodebuild archive \
    -project "$PROJECT" \
    -scheme "$APP_SCHEME" \
    -configuration Release \
    -destination "generic/platform=iOS" \
    -archivePath "$ARCHIVE" \
    "${AUTH[@]}" \
    -quiet

step "Uploading to App Store Connect"
xcodebuild -exportArchive \
    -archivePath "$ARCHIVE" \
    -exportOptionsPlist "$ROOT/scripts/ExportOptions.plist" \
    -exportPath "$BUILD_DIR/export" \
    "${AUTH[@]}"

step "Done"
echo "Kudos $VERSION ($BUILD) uploaded. It shows in TestFlight once App Store Connect finishes processing it."
if [[ $BUMP == 1 ]]; then
    echo "Commit the new build number:"
    echo "  git commit -am \"Build $BUILD\""
fi
