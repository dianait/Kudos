#!/bin/bash
# Usage: scripts/check-project.sh
# Fails when a Swift file would be left out of the build. Files inside the
# project's synchronized folders (Shared, Intents, Main, ...) are picked up by
# Xcode on their own; every other .swift file must be compiled by a target,
# i.e. appear in project.pbxproj as "<name>.swift in Sources". A file that
# isn't compiles nowhere, and a forgotten test file silently never runs.
# Plain bash + grep + sed: runs on Ubuntu (Lint job), macOS and Git Bash.
set -euo pipefail
cd "$(dirname "$0")/.."
PROJECT=kudos.xcodeproj/project.pbxproj

# Synchronized folder names (their paths in the pbxproj are relative to the
# parent group, so they are matched by folder name).
synced=$(sed -nE 's/.*isa = PBXFileSystemSynchronizedRootGroup;.* path = ([^;]+);.*/\1/p' "$PROJECT" | tr -d '"' | sort -u)
[ -n "$synced" ] || { echo "::error file=$PROJECT::No synchronized folders found: has the project format changed?"; exit 1; }

in_synced_folder() {
  local dir
  IFS=/ read -ra dirs <<< "$(dirname "$1")"
  for dir in "${dirs[@]}"; do
    grep -qxF "$dir" <<< "$synced" && return 0
  done
  return 1
}

# Each manual file needs its own "in Sources" entry, so two files with the
# same name need two.
missing=()
seen=""
while IFS= read -r file; do
  in_synced_folder "$file" && continue
  name=$(basename "$file")
  seen+="$name"$'\n'
  needed=$(grep -cxF "$name" <<< "$seen")
  have=$(grep -cF "/* $name in Sources */" "$PROJECT" || true)
  [ "$have" -ge "$needed" ] || missing+=("$file")
done < <(git ls-files 'kudos/*.swift' 'kudosTests/*.swift' 'KudosWidget/*.swift' 'kudosUITests/*.swift')

if [ ${#missing[@]} -gt 0 ]; then
  for file in "${missing[@]}"; do
    echo "::error file=$file::Not in any target: add it to $PROJECT (PBXFileReference, its group, PBXBuildFile, the target's Sources phase), or move it into a synchronized folder."
  done
  exit 1
fi
echo "Project OK: every Swift file outside the synchronized folders is in a target's Sources."
