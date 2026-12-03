#!/usr/bin/env bash
# Builds the app, installs it on a connected iPhone and opens it.
# Usage: scripts/install-device.sh              → first connected iPhone
#        DEVICE_ID=<udid> scripts/install-device.sh
source "$(dirname "$0")/common.sh"

if [[ -z "${DEVICE_ID:-}" ]]; then
    JSON="$(mktemp)"
    xcrun devicectl list devices --json-output "$JSON" >/dev/null
    # Paired real iPhones (not simulators). With more than one, ask for DEVICE_ID.
    DEVICE_ID=$(python3 -c '
import json, sys
devices = json.load(open(sys.argv[1]))["result"]["devices"]
phones = [d for d in devices
          if d["hardwareProperties"].get("deviceType") == "iPhone"
          and d["hardwareProperties"].get("reality") != "simulated"
          and d["connectionProperties"].get("pairingState") == "paired"]
if len(phones) == 1:
    print(phones[0]["hardwareProperties"]["udid"])
else:
    for d in phones:
        name, udid = d["deviceProperties"]["name"], d["hardwareProperties"]["udid"]
        print("  " + name + ": DEVICE_ID=" + udid, file=sys.stderr)
' "$JSON")
    rm -f "$JSON"
    [[ -n "$DEVICE_ID" ]] || fail "Pick an iPhone with DEVICE_ID (listed above), or pair one in Xcode."
fi

step "Building for $DEVICE_ID"
xcodebuild build \
    -project "$PROJECT" \
    -scheme "$APP_SCHEME" \
    -configuration Debug \
    -destination "id=$DEVICE_ID" \
    -derivedDataPath "$BUILD_DIR/DerivedData-device" \
    -allowProvisioningUpdates \
    -quiet

APP="$BUILD_DIR/DerivedData-device/Build/Products/Debug-iphoneos/$APP_SCHEME.app"
step "Installing"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP"

step "Opening"
xcrun devicectl device process launch --device "$DEVICE_ID" --terminate-existing "$BUNDLE_ID" \
    || echo "Installed, but it couldn't open: unlock the iPhone and open Kudos."
