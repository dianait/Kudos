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

step "Version"
ruby "$ROOT/scripts/version-open.rb" "$BUNDLE_ID" "$(current_version)"

[[ $RUN_TESTS == 1 ]] && "$ROOT/scripts/test.sh"
# A failed or cancelled run puts the build number back, so the tree stays
# clean and the next run isn't refused for uncommitted changes.
BUMPED=0
restore_build_number() {
    local status=$?
    if [[ $status != 0 && $BUMPED == 1 ]]; then
        git -C "$ROOT" checkout -- "$PBXPROJ"
        printf '\033[1;31m✖ Failed: build number put back to %s\033[0m\n' "$(current_build)" >&2
    fi
}
trap restore_build_number EXIT

if [[ $BUMP == 1 ]]; then
    step "Build number"
    # Higher than both the project and anything already uploaded, so a build
    # from CI (which doesn't commit its number) and one from the Mac never clash.
    UPLOADED="$(ruby "$ROOT/scripts/uploaded-build.rb" "$BUNDLE_ID")"
    LOCAL="$(current_build)"
    "$ROOT/scripts/bump-build.sh" "$(( (UPLOADED > LOCAL ? UPLOADED : LOCAL) + 1 ))"
    BUMPED=1
fi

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

BUMPED=0
step "Done"
echo "Kudos $VERSION ($BUILD) uploaded. It shows in TestFlight once App Store Connect finishes processing it."
if [[ $BUMP == 1 ]]; then
    echo "Commit the new build number:"
    echo "  git commit -am \"Build $BUILD\""
fi
