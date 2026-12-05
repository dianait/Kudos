#!/usr/bin/env bash
# Runs the unit tests (kudosTests) on a simulator. Exits non-zero if any fail.
# Usage: scripts/test.sh                 → newest available iPhone simulator
#        SIMULATOR="iPhone 17" scripts/test.sh
#
# Safe to run from several git worktrees at once (e.g. parallel coding agents):
# - each checkout builds into its own build/ folder, so builds never share DerivedData;
# - in a linked worktree the first build is seeded with an APFS clone of the main checkout's
#   build output (instant, no extra disk until files change), so it doesn't start from zero;
# - each linked worktree gets its own simulator ("Kudos-<folder>"), so tests in one checkout
#   never relaunch or reset the app under another one.
source "$(dirname "$0")/common.sh"

DERIVED="$BUILD_DIR/DerivedData-tests"
# The first entry of `git worktree list` is always the main checkout.
MAIN_ROOT=$(git -C "$ROOT" worktree list --porcelain | sed -n '1s/^worktree //p')
# A linked worktree has its own git dir; the main checkout's is the common one. (Comparing paths
# as text breaks on symlinks such as /tmp → /private/tmp.)
IN_WORKTREE=false
[[ "$(git -C "$ROOT" rev-parse --path-format=absolute --git-dir)" != \
   "$(git -C "$ROOT" rev-parse --path-format=absolute --git-common-dir)" ]] && IN_WORKTREE=true

# Newest available iPhone, as "name|runtime|device type".
newest_iphone() {
    xcrun simctl list devices available -j | python3 -c '
import json, re, sys
data = json.load(sys.stdin)["devices"]
def version(runtime):
    m = re.search(r"\.iOS-(\d+)-(\d+)$", runtime)
    return (int(m[1]), int(m[2])) if m else None
ios = sorted((version(k), k, v) for k, v in data.items() if version(k) and any(d["name"].startswith("iPhone") for d in v))
_, runtime, devices = ios[-1]
d = next(d for d in devices if d["name"].startswith("iPhone"))
print(d["name"] + "|" + runtime + "|" + d["deviceTypeIdentifier"])
'
}

if [[ -n "${SIMULATOR:-}" ]]; then
    DESTINATION="platform=iOS Simulator,name=$SIMULATOR"
elif $IN_WORKTREE; then
    IFS='|' read -r BASE RUNTIME DEVICE_TYPE <<< "$(newest_iphone)"
    SIMULATOR="Kudos-$(basename "$ROOT")"
    UDID=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
name = sys.argv[1]
print(next((d["udid"] for v in json.load(sys.stdin)["devices"].values() for d in v if d["name"] == name), ""))
' "$SIMULATOR")
    if [[ -z "$UDID" ]]; then
        step "Creating simulator $SIMULATOR (a $BASE) for this worktree"
        UDID=$(xcrun simctl create "$SIMULATOR" "$DEVICE_TYPE" "$RUNTIME")
    fi
    DESTINATION="id=$UDID"
else
    IFS='|' read -r SIMULATOR _ _ <<< "$(newest_iphone)"
    DESTINATION="platform=iOS Simulator,name=$SIMULATOR"
fi

if $IN_WORKTREE && [[ ! -d "$DERIVED" ]]; then
    SEED="$MAIN_ROOT/build/DerivedData-tests"
    if [[ -d "$SEED" ]]; then
        step "Seeding the build from the main checkout (APFS clone)"
        mkdir -p "$BUILD_DIR"
        # cp -c clones instead of copying; if the disk isn't APFS, build from scratch instead.
        cp -c -R "$SEED" "$DERIVED" 2>/dev/null || { rm -rf "$DERIVED"; echo "Could not clone $SEED: building from scratch"; }
    else
        echo "No build to reuse in the main checkout yet: run scripts/test.sh there once to speed up new worktrees."
    fi
fi

step "Unit tests on $SIMULATOR"
xcodebuild test \
    -project "$PROJECT" \
    -scheme kudosTests \
    -destination "$DESTINATION" \
    -derivedDataPath "$DERIVED" \
    CODE_SIGNING_ALLOWED=NO \
    -quiet
echo "Tests passed"
if $IN_WORKTREE; then
    echo "Before removing this worktree, delete its simulator: xcrun simctl delete \"$SIMULATOR\""
fi
