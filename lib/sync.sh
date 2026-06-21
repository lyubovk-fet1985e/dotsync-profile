#!/usr/bin/env bash
# shellcheck shell=bash
#
# State detection and application of whitelist entries.

# dotsync_entry_state SOURCE_PATH TARGET_PATH MODE
dotsync_entry_state() {
  local source="$1"
  local target="$2"
  local mode="$3"

  if [ ! -e "$source" ]; then
    printf 'missing-source\n'
    return 0
  fi

  if [ "$mode" = 'link' ]; then
    if [ -L "$target" ] && [ "$(readlink "$target")" = "$source" ]; then
      printf 'link-ok\n'
    else
      printf 'differs\n'
    fi
    return 0
  fi

  if [ ! -e "$target" ]; then
    printf 'absent\n'
  elif cmp -s "$source" "$target"; then
    printf 'same\n'
  else
    printf 'differs\n'
  fi
}

# dotsync_plan WHITELIST ROOT HOME
# Emit: state|mode|source_path|target_path
dotsync_plan() {
  local whitelist="$1"
  local root="$2"
  local home="$3"
  local source target mode source_path target_path state

  while IFS='|' read -r source target mode; do
    [ -n "$source" ] || continue
    source_path=$(dotsync_entry_source "$root" "$source")
    target_path=$(dotsync_entry_target "$home" "$target")
    state=$(dotsync_entry_state "$source_path" "$target_path" "$mode")
    printf '%s|%s|%s|%s\n' "$state" "$mode" "$source_path" "$target_path"
  done < <(dotsync_load_whitelist "$whitelist")
}

# dotsync_render_plan
# Human readable table read from stdin.
dotsync_render_plan() {
  local state mode source target
  printf '%-14s %-5s %s\n' 'STATE' 'MODE' 'TARGET'
  while IFS='|' read -r state mode source target; do
    [ -n "$state" ] || continue
    printf '%-14s %-5s %s\n' "$state" "$mode" "$target"
  done
}

# dotsync_plan_dirty PLAN_FILE
dotsync_plan_dirty() {
  local plan_file="$1"
  grep -Eq '^(differs|absent|missing-source)\|' "$plan_file"
}

# dotsync_apply_plan PLAN_FILE DRY_RUN
dotsync_apply_plan() {
  local plan_file="$1"
  local dry_run="$2"
  local state mode source target parent

  while IFS='|' read -r state mode source target; do
    [ -n "$state" ] || continue
    if [ "$state" = 'missing-source' ]; then
      printf 'skip %s: source missing\n' "$source" >&2
      continue
    fi
    if [ "$state" = 'same' ] || [ "$state" = 'link-ok' ]; then
      printf 'keep %s\n' "$target"
      continue
    fi
    if [ "$dry_run" -eq 1 ]; then
      printf 'would %s %s -> %s\n' "$mode" "$source" "$target"
      continue
    fi
    parent=$(dirname -- "$target")
    mkdir -p -- "$parent"
    if [ "$mode" = 'link' ]; then
      ln -sfn -- "$source" "$target"
      printf 'link %s\n' "$target"
    else
      cp -- "$source" "$target"
      printf 'copy %s\n' "$target"
    fi
  done < "$plan_file"
}
