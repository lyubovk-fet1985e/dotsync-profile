#!/usr/bin/env bash
set -eu

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/dotsync-tests.XXXXXX")
trap 'rm -rf "$WORK"' EXIT

PASS=0
FAIL=0

check() {
  local name="$1"
  local fn="$2"
  if "$fn"; then
    PASS=$((PASS + 1))
    printf 'ok   %s\n' "$name"
  else
    FAIL=$((FAIL + 1))
    printf 'fail %s\n' "$name"
  fi
}

setup_fixture() {
  mkdir -p "$WORK/repo/home" "$WORK/dest"
  printf 'export EDITOR=vi\n' > "$WORK/repo/home/bashrc"
  printf '[user]\n\tname = test\n' > "$WORK/repo/home/gitconfig"
  cat > "$WORK/repo/whitelist.json" <<'JSON'
{
  "version": 1,
  "entries": [
    { "source": "home/bashrc", "target": "~/.bashrc", "mode": "copy" },
    { "source": "home/gitconfig", "target": "~/.gitconfig", "mode": "copy" }
  ]
}
JSON
}

run_dotsync() {
  "$ROOT_DIR/bin/dotsync" "$@" --whitelist "$WORK/repo/whitelist.json" --home "$WORK/dest"
}

plan_reports_absent() {
  local output
  output=$(run_dotsync plan)
  case "$output" in
    *absent*) return 0 ;;
    *) return 1 ;;
  esac
}

verify_fails_before_apply() {
  if run_dotsync verify >/dev/null 2>&1; then
    return 1
  fi
  return 0
}

dry_run_writes_nothing() {
  run_dotsync apply --dry-run >/dev/null
  [ ! -e "$WORK/dest/.bashrc" ]
}

apply_copies_files() {
  run_dotsync apply >/dev/null
  cmp -s "$WORK/repo/home/bashrc" "$WORK/dest/.bashrc"
}

verify_passes_after_apply() {
  run_dotsync verify >/dev/null 2>&1
}

rejects_duplicate_target() {
  cat > "$WORK/bad.json" <<'JSON'
{
  "version": 1,
  "entries": [
    { "source": "home/bashrc", "target": "~/.bashrc", "mode": "copy" },
    { "source": "home/gitconfig", "target": "~/.bashrc", "mode": "copy" }
  ]
}
JSON
  if "$ROOT_DIR/bin/dotsync" plan --whitelist "$WORK/bad.json" --home "$WORK/dest" >/dev/null 2>&1; then
    return 1
  fi
  return 0
}

setup_fixture

check 'plan reports absent targets' plan_reports_absent
check 'verify fails before apply' verify_fails_before_apply
check 'dry run writes nothing' dry_run_writes_nothing
check 'apply copies files' apply_copies_files
check 'verify passes after apply' verify_passes_after_apply
check 'duplicate target is rejected' rejects_duplicate_target

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
