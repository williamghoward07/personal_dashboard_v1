#!/usr/bin/env bash
# Stop hook: run scripts/check.sh when code changed since the last passing run.
# Usage: on-stop.sh [package ...]   (packages scripts/check.sh accepts; none = whole repo)
# Exit 0: Claude may stop. Exit 2: checks failed, Claude reads stderr and fixes.
# Gives up after 3 failed attempts per session so a stuck check can't loop forever.
PKGS=("$@")
input=$(cat)
sid=$(printf '%s' "$input" | sed -n 's/.*"session_id" *: *"\([^"]*\)".*/\1/p')
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 2
gitdir=$(git rev-parse --absolute-git-dir 2>/dev/null) || exit 0
state="$gitdir/claude-check"; mkdir -p "$state"

# Changed = everything not yet on origin/main (commits and uncommitted work).
base=$(git merge-base HEAD origin/main 2>/dev/null || git rev-parse HEAD)
changed=$( { git diff --name-only "$base"; git ls-files --others --exclude-standard; } | sort -u)
code=$(printf '%s\n' "$changed" | grep -vE '\.(md|txt|png|jpe?g|gif|svg|pdf)$|^(design|marketing|docs)/' | grep -v '^$')
[ -z "$code" ] && exit 0

# Skip if nothing changed since the last passing run.
fp=$( { git rev-parse HEAD; git diff "$base"; git ls-files --others --exclude-standard -z | xargs -0 cat 2>/dev/null; } | shasum | cut -c1-40)
[ "$(cat "$state/pass" 2>/dev/null)" = "$fp" ] && exit 0

args=()
if [ ${#PKGS[@]} -gt 0 ]; then
  for p in "${PKGS[@]}"; do printf '%s\n' "$code" | grep -q "^$p/" && args+=("$p"); done
  if [ ${#args[@]} -eq 0 ]; then echo "$fp" > "$state/pass"; exit 0; fi
fi

tries="$state/${sid:-unknown}.tries"
n=$(( $(cat "$tries" 2>/dev/null || echo 0) + 1 ))
if bash scripts/check.sh "${args[@]}" > "$state/last.log" 2>&1; then
  echo "$fp" > "$state/pass"; rm -f "$tries"; exit 0
fi
if [ "$n" -gt 3 ]; then
  rm -f "$tries"; exit 0   # gave up; attempt 3's message already told Claude to report it
fi
echo "$n" > "$tries"
{
  echo "scripts/check.sh ${args[*]} failed (attempt $n of 3). Fix the cause, not the test."
  [ "$n" -eq 3 ] && echo "This is the last attempt: if you can't fix it, tell the user exactly which checks fail and why."
  tail -n 60 "$state/last.log"
} >&2
exit 2
