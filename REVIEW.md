# Review rules

- **Important** means: data loss or a table without own-row RLS; an AI call outside `lib/ai/gemini.ts` or not logged to `ai_usage`; anything written without the user confirming (Capture, Brain Dump, Blackboard dates); Blackboard credentials stored or files downloaded beyond handbooks and briefs; a breach of an integration boundary in CLAUDE.md; or a non-re-runnable migration.
- UI that ignores `DESIGN.md` tokens or rebuilds a shared component is worth one comment, not one per line.
- Every claim about behaviour needs a file and line.
- If a pattern is wrong in one place, find and fix it everywhere.
- Skip lockfiles, generated code, and anything `scripts/check.sh` already checks.
- Report five nits at most.
