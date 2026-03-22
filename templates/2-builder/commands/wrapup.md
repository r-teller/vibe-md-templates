---
description: Full session wrapup — verify, commit, update work items, handoff, retro
tier: builder
version: 1.1.0
created: 2026-03-21
changelog:
  - 1.1.0 (2026-03-21): Add tracker-conditional blocks
  - 1.0.0 (2026-03-21): Initial tiered version
---

# /wrapup — Full Session Wrapup

> **Philosophy:** No wrap-up, no merge. If you don't wrap up, your next session starts by rediscovering decisions.

Battle-tested session close with verification gate, structured handoff, and retrospective.

## Steps

### 1. Verification Gate

**No green, no commit.**

Run the full verification suite before touching git:
- **Build:** project-specific build command (e.g., `npm run build`, `cargo build`)
- **Typecheck:** if applicable (e.g., `npx tsc --noEmit`, `mypy .`)
- **Tests:** project test runner (e.g., `npm test`, `pytest`, `cargo test`)
- **Linter:** project linter (e.g., `npm run lint`, `ruff check .`)

Customize commands based on the project stack found in `.claude/claude.md` or `package.json` / `Cargo.toml` / etc.

**If any step fails, stop and fix before continuing.** Do not proceed to commit with a red build.

### 2. Git & Code Status

- Run `git status` to see all changes
- Stage relevant files with `git add`
- Commit using Conventional Commits format: `feat:`, `fix:`, `refactor:`, `docs:`, `test:`, `chore:`
<!-- tracker:beads -->
- Reference bead IDs in commit messages where applicable (e.g., `feat: add auth flow [BD-12]`)
<!-- /tracker:beads -->
<!-- tracker:github -->
- Reference issue numbers in commit messages where applicable (e.g., `feat: add auth flow (#12)`)
<!-- /tracker:github -->
<!-- tracker:none -->
- Write descriptive commit messages summarizing the change and its purpose
<!-- /tracker:none -->
- If multiple logical changes, create multiple commits

<!-- tracker:beads -->
### 3. Beads Issue Updates

Process all beads affected by this session:
- **Close completed:** `bd close <id>` for finished work
- **Update in-progress:** `bd update <id> --status in_progress` for partial work
- **Create follow-ups:** `bd create "<title>"` for discovered work items
- **Add comments:** `bd comment <id> "<note>"` with implementation details or decisions made
<!-- /tracker:beads -->
<!-- tracker:github -->
### 3. Issue Updates

Process all issues affected by this session:
- **Close completed:** `gh issue close <number>` for finished work
- **Update in-progress:** `gh issue comment <number> --body "Progress: [summary]"` for partial work
- **Create follow-ups:** `gh issue create --title "<title>" --label "discovered"` for discovered work items
- **Add labels:** `gh issue edit <number> --add-label "done"` to mark completion
<!-- /tracker:github -->
<!-- tracker:none -->
### 3. Work Status Notes

Review what was accomplished and what remains:
- Note completed items for the handoff
- Note any discovered work or follow-up tasks
- Record any decisions made during the session
<!-- /tracker:none -->

### 4. Archive Plans (recommended)

If a plan was created during this session:
<!-- tracker:beads -->
- Ensure all work items from the plan exist as beads
- Add plan context as comments on relevant beads: `bd comment <id> "Plan context: <summary>"`
<!-- /tracker:beads -->
<!-- tracker:github -->
- Ensure all work items from the plan exist as GitHub Issues
- Add plan context as comments on relevant issues
<!-- /tracker:github -->
<!-- tracker:none -->
- Note any remaining work items for the handoff
<!-- /tracker:none -->
- Save the plan to `.archive/plans/<feature-name>.md` for historical reference
  - Strip `feature/` or `fix/` prefix from branch name for the filename
  - Example: branch `feature/work-20260321-auth-flow` → `.archive/plans/auth-flow.md`
- Plans in `.archive/` are gitignored by default (local-only). Remove the gitignore rule if your team wants shared history.

### 5. Doc Gap Capture (recommended)

Review the session for information that was needed but not documented:
- Was there a config detail you had to discover?
- A convention that wasn't written down?
- A dependency version that matters but wasn't tracked?

Append findings to `.claude/enhancements.md` (create if it doesn't exist):

```markdown
## [date] — Doc Gap: [short description]
- **What was needed:** [information that was missing]
- **Where the gap is:** [which doc file should have had it]
- **Suggested fix:** [what to add and where]
```

### 6. Documentation Updates

Prepend a new entry to `.claude/changelog.yaml` following the `template_entry` schema at the top of the file. Include version bump, summary, items closed, and changes grouped by area.

### 7. Sync and Push

- Run `git pull --rebase` to catch any remote changes
<!-- tracker:beads -->
- Run `bd sync` to ensure beads are up to date
<!-- /tracker:beads -->
- Run `git push`
- **Critical:** Work is not complete until push succeeds. If push fails, resolve and retry.

### 8. Handoff Note

Prepend a new entry to `.claude/handoff.yaml` following the `template_entry` schema at the top of the file. Add the entry at the beginning of the `entries:` list so `entries[0]` is always the most recent session.

```yaml
- date: "2026-03-21 18:00 UTC"
  branch: "feature/work-20260321-auth-flow"
  focus: [feature]
  completed:
    - "item-id: implemented auth middleware"
  discovered:
    - "item-id: found session expiry edge case"
  in_progress:
    - "item-id: frontend login form 80% done"
  blockers: []
  next_steps:
    - "item-id: finish login form"
    - "item-id: add token refresh"
  commits: ["abc1234", "def5678"]
```

### 9. Retro (recommended)

Ask the user three questions and wait for responses:

1. **What went well this session?** — Reinforce good patterns.
<!-- tracker:beads -->
2. **What burned time?** — Capture as a bead (`bd create`) or enhancement in `.claude/enhancements.md` so it gets addressed.
<!-- /tracker:beads -->
<!-- tracker:github -->
2. **What burned time?** — Capture as an issue (`gh issue create`) or enhancement in `.claude/enhancements.md` so it gets addressed.
<!-- /tracker:github -->
<!-- tracker:none -->
2. **What burned time?** — Capture in `.claude/enhancements.md` so it gets addressed.
<!-- /tracker:none -->
3. **What should never happen again?** — If actionable, add as a CORRECT/WRONG pattern in `rules/standards.md`. Do NOT modify `rules/workflow.md` — that file is kit-managed and will be overwritten by updates.

### 10. Improve Session Startup

Evaluate whether `/gogogo` needs updates based on this session:
- Did startup miss something important?
- Was context loaded that wasn't needed?
- Should the options presented be different?

If changes are warranted, note them in `.claude/enhancements.md` for later.
