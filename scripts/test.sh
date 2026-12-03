#!/usr/bin/env bash
# Runs the unit tests (kudosTests) on a simulator. Exits non-zero if any fail.
# Usage: scripts/test.sh                 → newest available iPhone simulator
#        SIMULATOR="iPhone 17" scripts/test.sh
source "$(dirname "$0")/common.sh"

if [[ -z "${SIMULATOR:-}" ]]; then
    SIMULATOR=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
data = json.load(sys.stdin)["devices"]
def version(runtime):
    m = re.search(r"\.iOS-(\d+)-(\d+)$", runtime)
    return (int(m[1]), int(m[2])) if m else None
ios = [(version(k), v) for k, v in data.items() if version(k) and any(d["name"].startswith("iPhone") for d in v)]
ios.sort(key=lambda kv: kv[0])
print(next(d["name"] for d in ios[-1][1] if d["name"].startswith("iPhone")))
')
fi

step "Unit tests on $SIMULATOR"
xcodebuild test \
    -project "$PROJECT" \
    -scheme kudosTests \
    -destination "platform=iOS Simulator,name=$SIMULATOR" \
    -derivedDataPath "$BUILD_DIR/DerivedData-tests" \
    CODE_SIGNING_ALLOWED=NO \
    -quiet
echo "Tests passed"
