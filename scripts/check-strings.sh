#!/bin/bash
# Usage: scripts/check-strings.sh
# Fails when a localization key would show raw to users:
# - en and es .strings files of the same table must have the same keys
# - no key twice in one file (the last one silently wins)
# - every "key".localized in the app, and every String(localized: "key")
#   in the widget, must exist in that target's English and Spanish tables
# Plain bash + grep + sed: runs on Ubuntu (Lint job), macOS and Git Bash.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_STRINGS=kudos/Presentation/Utilities/Localization
WIDGET_STRINGS=KudosWidget
TABLES=(
  "$APP_STRINGS/%s.lproj/Localizable.strings"
  "$WIDGET_STRINGS/%s.lproj/Localizable.strings"
  "kudos/Intents/%s.lproj/AppShortcuts.strings"
)
failed=0

fail() {
  echo "::error file=$1::$2"
  failed=1
}

# Keys of a .strings file, one per line, in file order.
keys() {
  sed -nE 's/^[[:space:]]*"((\\.|[^"\\])*)"[[:space:]]*=.*/\1/p' "$1"
}

for pattern in "${TABLES[@]}"; do
  en=$(printf "$pattern" en)
  es=$(printf "$pattern" es)
  for file in "$en" "$es"; do
    dupes=$(keys "$file" | sort | uniq -d)
    [ -z "$dupes" ] || fail "$file" "Duplicate keys: $(echo $dupes)"
  done
  only_en=$(comm -23 <(keys "$en" | sort -u) <(keys "$es" | sort -u))
  only_es=$(comm -13 <(keys "$en" | sort -u) <(keys "$es" | sort -u))
  [ -z "$only_en" ] || fail "$es" "Missing in Spanish (present in English): $(echo $only_en)"
  [ -z "$only_es" ] || fail "$en" "Missing in English (present in Spanish): $(echo $only_es)"
done

# Keys used in code must exist (checked against English: the parity check
# above covers Spanish).
check_used() {
  local table=$1 used=$2 missing
  missing=$(comm -23 <(echo "$used" | sort -u) <(keys "$table" | sort -u))
  [ -z "$missing" ] || fail "$table" "Used in code but not defined: $(echo $missing)"
}
check_used "$APP_STRINGS/en.lproj/Localizable.strings" \
  "$(grep -rhoE '"[A-Za-z0-9_.]+"\.localized' kudos --include='*.swift' | sed -E 's/^"(.*)"\.localized$/\1/' || true)"
check_used "$WIDGET_STRINGS/en.lproj/Localizable.strings" \
  "$(grep -rhoE 'String\(localized: "[A-Za-z0-9_.]+"' KudosWidget --include='*.swift' | sed -E 's/.*"(.*)"$/\1/' || true)"

if [ "$failed" = 0 ]; then
  echo "Strings OK: en and es match, no duplicates, every key used in code exists."
fi
exit "$failed"
