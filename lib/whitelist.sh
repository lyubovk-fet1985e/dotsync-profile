#!/usr/bin/env bash
# shellcheck shell=bash
#
# Whitelist parsing helpers. Every function here is free of side effects
# except dotsync_die, which terminates the process on malformed input.

dotsync_die() {
  printf 'dotsync: %s\n' "$1" >&2
  exit 2
}

# dotsync_expand_home PATH HOME_DIR
# Replace a leading ~ with the destination home directory.
dotsync_expand_home() {
  local path="$1"
  local home="$2"

  case "$path" in
    '~') printf '%s\n' "$home" ;;
    '~/'*) printf '%s/%s\n' "$home" "${path#\~/}" ;;
    *) printf '%s\n' "$path" ;;
  esac
}

# dotsync_load_whitelist FILE
# Print one record per entry as: source|target|mode
dotsync_load_whitelist() {
  local file="$1"
  [ -f "$file" ] || dotsync_die "whitelist not found: $file"

  python3 - "$file" <<'PY'
import json
import sys

path = sys.argv[1]
with open(path, encoding="utf-8") as handle:
    document = json.load(handle)

entries = document.get("entries")
if not isinstance(entries, list) or not entries:
    sys.exit("whitelist: entries must be a non-empty list")

seen = set()
for entry in entries:
    if not isinstance(entry, dict):
        sys.exit("whitelist: entry must be an object")
    source = entry.get("source", "")
    target = entry.get("target", "")
    mode = entry.get("mode", "copy")
    if not source or not target:
        sys.exit("whitelist: entry needs source and target")
    if source.startswith("/") or ".." in source.split("/"):
        sys.exit("whitelist: unsafe source " + source)
    if mode not in ("copy", "link"):
        sys.exit("whitelist: unknown mode " + mode)
    if target in seen:
        sys.exit("whitelist: duplicate target " + target)
    seen.add(target)
    print("|".join((source, target, mode)))
PY
}

# dotsync_entry_source ROOT SOURCE
dotsync_entry_source() {
  printf '%s/%s\n' "$1" "$2"
}

# dotsync_entry_target HOME TARGET
dotsync_entry_target() {
  dotsync_expand_home "$2" "$1"
}
