#!/usr/bin/env bash
# Run every fast check. Used by the Claude Stop hook and by CI.
# Lint is not here yet: main has existing eslint errors (see the PR that added this).
set -uo pipefail
cd "$(dirname "$0")/.."
failed=()
if [ ! -d node_modules ] || [ package-lock.json -nt node_modules/.package-lock.json ]; then
  npm ci --no-audit --no-fund --loglevel=error || failed+=("npm ci")
fi
echo "::group::tests";     npx vitest run   || failed+=("tests");     echo "::endgroup::"
echo "::group::typecheck"; npx tsc --noEmit || failed+=("typecheck"); echo "::endgroup::"
if [ ${#failed[@]} -gt 0 ]; then printf '\nFAILED:\n'; printf '  - %s\n' "${failed[@]}"; exit 1; fi
echo; echo "All checks passed."
