#!/usr/bin/env bash
# Sends the newest TestFlight build of the current version to App Review.
# The version goes live as soon as Apple approves it.
#
# Needs the same App Store Connect API key as testflight.sh (see scripts/README.md).
#
# Usage: scripts/appstore.sh <notes file> [build number]
#   <notes file>: the "What's New" text, same for every language
source "$(dirname "$0")/common.sh"

NOTES="${1:-}"
[[ -f "$NOTES" ]] || fail "Usage: scripts/appstore.sh <notes file>  (the \"What's New\" text)"
: "${ASC_KEY_ID:?Set ASC_KEY_ID (see scripts/README.md)}"
: "${ASC_ISSUER_ID:?Set ASC_ISSUER_ID (see scripts/README.md)}"
: "${ASC_KEY_PATH:?Set ASC_KEY_PATH (see scripts/README.md)}"

ruby "$ROOT/scripts/appstore.rb" "$BUNDLE_ID" "$(current_version)" "$NOTES" ${2:+"$2"}
