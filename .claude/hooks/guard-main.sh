#!/usr/bin/env bash
# PreToolUse guard (Bash): changes go through PRs, so block commits, merges and
# pushes on main, and pushes that target main from any branch. Exit 2 blocks the call.
input=$(cat)
field() { printf '%s' "$input" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get("tool_input",{}).get("command","") if sys.argv[1]=="cmd" else d.get("cwd","."))' "$1" 2>/dev/null; }
cmd=$(field cmd); cwd=$(field cwd)
[ -n "$cmd" ] || exit 0
printf '%s' "$cmd" | grep -qE '(^|[^[:alnum:]_-])git[[:space:]]' || exit 0
branch=$(git -C "${cwd:-.}" branch --show-current 2>/dev/null)
on_main=0; [[ "$branch" == "main" || "$branch" == "master" ]] && on_main=1
if [ $on_main -eq 1 ] && printf '%s' "$cmd" | grep -qE 'git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+(commit|merge|cherry-pick|revert|am|push)([[:space:]]|$)'; then
  echo "Blocked: you're on $branch. Create a branch (git switch -c claude/<topic>), commit there, push it and open a PR. The user merges." >&2
  exit 2
fi
if printf '%s' "$cmd" | grep -qE 'git[[:space:]].*push.*([[:space:]]|:)(main|master)([[:space:]]|$)'; then
  echo "Blocked: pushing to main. Push your branch and open a PR instead; the user merges." >&2
  exit 2
fi
exit 0
