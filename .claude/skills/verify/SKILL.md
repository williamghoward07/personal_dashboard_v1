---
name: verify
description: Prove a dashboard change works by running it, not just by passing tests. Use before saying a change is done or opening a PR.
---

# Verify a change

1. `bash scripts/check.sh` (vitest and typecheck). The Stop hook runs it too. Also run `npx eslint <files you changed>`; don't add new lint errors.
2. Run the part you changed:
   - **UI:** start the dev server (`.claude/dev-server.sh` or `npm run dev`) and check the page in Will's signed-in Comet browser through Claude in Chrome, not the built-in pane, which can't log in. Take a screenshot of the changed state, and check it against `DESIGN.md`.
   - **API routes:** call them and show the request and response, plus one request that should be rejected (signed out, bad input).
   - **Migrations:** confirm what's live first, apply it, then query the table to show it worked.
3. In the PR description, list the commands, the output or screenshot, and the failure case you tried. Say plainly if something couldn't be verified.
