#!/usr/bin/env bash
# Kudos guardrails, same as the Lint workflow. Errors fail; warnings are shown.
# Needs SwiftLint (brew install swiftlint) or Docker.
# Usage: scripts/lint.sh
source "$(dirname "$0")/common.sh"
cd "$ROOT"

step "SwiftLint"
if command -v swiftlint >/dev/null; then
    swiftlint lint --quiet
elif command -v docker >/dev/null; then
    docker run --rm -v "$ROOT:/work" -w /work ghcr.io/realm/swiftlint:0.65.1 swiftlint lint --quiet
else
    fail "Install SwiftLint (brew install swiftlint) or Docker"
fi
