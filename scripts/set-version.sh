#!/usr/bin/env bash
# Sets the version (MARKETING_VERSION) of every target.
# Usage: scripts/set-version.sh 1.11
source "$(dirname "$0")/common.sh"

NEW="${1:-}"
[[ "$NEW" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]] || fail "Usage: scripts/set-version.sh <x.y[.z]>  (now $(current_version))"

sed -i '' -E "s/MARKETING_VERSION = [0-9.]+;/MARKETING_VERSION = $NEW;/" "$PBXPROJ"
echo "Version → $NEW (build $(current_build))"
