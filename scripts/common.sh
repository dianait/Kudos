# Shared settings for the scripts in this folder. Sourced, not run.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT/kudos.xcodeproj"
PBXPROJ="$PROJECT/project.pbxproj"
APP_SCHEME="kudos"
BUNDLE_ID="dev.dianait.kudosapp"
BUILD_DIR="$ROOT/build"

# Use a specific Xcode with DEVELOPER_DIR=/Applications/Xcode-xx.app/Contents/Developer
if [[ -n "${DEVELOPER_DIR:-}" ]]; then export DEVELOPER_DIR; fi

step() { printf '\n\033[1;33m▸ %s\033[0m\n' "$*"; }
fail() { printf '\033[1;31m✖ %s\033[0m\n' "$*" >&2; exit 1; }

# Highest CURRENT_PROJECT_VERSION in the project (all targets share it).
current_build() {
    grep -Eo 'CURRENT_PROJECT_VERSION = [0-9]+;' "$PBXPROJ" | grep -Eo '[0-9]+' | sort -n | tail -1
}

current_version() {
    grep -Eo 'MARKETING_VERSION = [0-9.]+;' "$PBXPROJ" | grep -Eo '[0-9.]+[0-9]' | sort -V | tail -1
}
