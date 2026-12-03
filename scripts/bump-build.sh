#!/usr/bin/env bash
# Sets the build number (CURRENT_PROJECT_VERSION) of every target.
# Usage: scripts/bump-build.sh        → current highest + 1
#        scripts/bump-build.sh 42     → exactly 42
source "$(dirname "$0")/common.sh"

NEW="${1:-$(( $(current_build) + 1 ))}"
[[ "$NEW" =~ ^[0-9]+$ ]] || fail "Build number must be a whole number: $NEW"

sed -i '' -E "s/CURRENT_PROJECT_VERSION = [0-9]+;/CURRENT_PROJECT_VERSION = $NEW;/" "$PBXPROJ"
echo "Build number → $NEW (version $(current_version))"
