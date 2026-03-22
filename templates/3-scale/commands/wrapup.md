---
description: Full session wrapup — verify, commit, update work items, handoff with progress, retro
tier: scale
version: 2.0.0
created: 2026-03-21
changelog:
  - 2.0.0 (2026-03-21): Full rewrite — TaskCreate enforcement, beads validation, token tracking, context doc checklist
  - 1.1.0 (2026-03-21): Add tracker-conditional blocks, env health check updates
  - 1.0.0 (2026-03-21): Initial tiered version
---

# /wrapup — Full Session Wrapup

> **Philosophy:** No wrap-up, no merge. If you don't wrap up, your next session starts by rediscovering decisions.

**IMPORTANT: You MUST use TaskCreate to create a task for EVERY checklist item below BEFORE starting any work. Then use TaskUpdate to mark each task `in_progress` when you start it and `completed` when done. Do NOT skip any task — if a step is not applicable, mark it completed with a note explaining why. The user can see task progress and will hold you accountable for completing every item.**

Create all tasks first, then work through them in order:

---

### Task 1: Archive Plan Files

If a plan was created during this session, ensure it's saved to `.archive/plans/`:

- Check if a plan file exists for the current work
- Save/move to `.archive/plans/<feature-name>.md` using the naming convention:
  - Strip `feature/` or `fix/` prefix from branch name
  - Strip work ID prefix (`work-YYYYMMDD-` or similar)
  - Use remaining description as filename
  - Example: `feature/work-20260321-auth-flow` → `.archive/plans/auth-flow.md`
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
- Plans persist after branch merge for historical reference
- **If no plans were created:** mark completed with "No plans to archive"

### Task 2: Build Verification

**No green, no commit.**

Run the full verification suite. Read `architecture.md` or `package.json` / `Cargo.toml` / `pyproject.toml` to determine the correct commands:

- **Typecheck:** if applicable (e.g., `npx tsc --noEmit`, `mypy .`)
- **Tests:** project test runner (e.g., `npm test`, `pytest tests/ -q`, `cargo test`)
- **Linter:** project linter (e.g., `npm run lint`, `ruff check .`)
- **E2E tests:** if configured (e.g., `npm run test:e2e`, `npx playwright test`)
  - If E2E tests fail due to infrastructure (backend/frontend not running), note it and skip
  - If E2E tests fail due to actual regressions, fix before committing
<!-- tracker:beads -->
- **Bead lint:** run `bd lint` on any beads closed this session to validate completeness
<!-- /tracker:beads -->

**Do NOT proceed to commit if builds fail — fix first.**

<!-- tracker:beads -->
### Task 3: Beads Issue Updates

Update issue tracking for work completed this session:
- **Close completed:** `bd close <id>` for finished work
- **Update in-progress:** `bd update <id> --status in_progress` for partial work
- **Create follow-ups:** `bd create "<title>"` for discovered work items
- **Add comments:** `bd comment <id> "<note>"` with implementation details or decisions made
- **Validate effort forecasts:** `bd comment <id> "Effort: forecast=N actual=N"` — compare estimated vs actual
- **If no beads changed:** mark completed with "No beads to update"

### Task 3b: Validate Beads

For each bead created or touched this session, run the readiness checklist:
- [ ] `bd lint <id>` — no warnings (acceptance criteria, required sections)
- [ ] Effort Forecast section present in description or comments
- [ ] Priority assigned
- [ ] Epic parent assigned (or justified as standalone)
- [ ] Dependencies set if sequencing matters

Then:
- **Assign orphaned beads** to existing epics using `bd dep add <bead-id> <epic-id> -t parent-child`
- If no existing epic fits, evaluate whether a new epic is warranted (3+ related orphans) or leave as standalone
- Run `bd epic status` to verify epic health after assignments
- **If no beads created or touched:** mark completed with "No beads to validate"

### Task 3c: Finalize Token Tracking

Review `.claude/tmp/{session_id}.json` and finalize token data:

1. **Stop active tracking** for any `worked_beads` entries with `stopped: null`:
   `.claude/hooks/token-tracking.sh stop <segment_id> <transcript> --json`
2. **Set stopped timestamps** on all open entries
3. **Add effort comments** to any beads missing them via `bd comment`
4. Record the token output in the handoff.yaml entry under `token_usage`
5. **Delete** `.claude/tmp/{session_id}.json` after data is captured
- **If no session tracker** (ad-hoc session): mark completed with "No session tracker — ad-hoc session"
<!-- /tracker:beads -->
<!-- tracker:github -->
### Task 3: Issue Updates

Process all issues affected by this session:
- **Close completed:** `gh issue close <number>` for finished work
- **Update in-progress:** `gh issue comment <number> --body "Progress: [summary]"` for partial work
- **Create follow-ups:** `gh issue create --title "<title>" --label "discovered"` for discovered work items
- **Add labels:** `gh issue edit <number> --add-label "done"` to mark completion

### Task 3b: Finalize Token Tracking

If token tracking was started:
1. `.claude/hooks/token-tracking.sh stop <work-id> <transcript> --json`
2. Record in handoff.yaml under `token_usage`
3. Delete `.claude/tmp/{session_id}.json`
- **If no session tracker:** mark completed with "Ad-hoc session"
<!-- /tracker:github -->
<!-- tracker:none -->
### Task 3: Work Status Notes

Review what was accomplished and what remains:
- Note completed items for the handoff
- Note any discovered work or follow-up tasks
- Record any decisions made during the session

### Task 3b: Finalize Token Tracking

If token tracking was started:
1. `.claude/hooks/token-tracking.sh stop <work-id> <transcript> --json`
2. Record in handoff.yaml under `token_usage`
3. Delete `.claude/tmp/{session_id}.json`
- **If no session tracker:** mark completed with "Ad-hoc session"
<!-- /tracker:none -->

### Task 4: Log Documentation Enhancements

**Run this BEFORE updating any `.claude/*.md` files.**

Review the session and log documentation gaps discovered to `.claude/enhancements.md`:
- Did you need information that wasn't in `.claude/*.md` and had to discover it from source code or trial-and-error?
- Log new gaps using the template in `enhancements.md`: what was needed, where the gap is, suggested fix
- Categories to check: data model, API routes, business logic, frontend components, schemas/types, process
- **If no gaps discovered:** mark completed with "No documentation gaps to log"

### Task 5: Update changelog.yaml

**Prepend** a new entry to the top of the `entries:` list in `.claude/changelog.yaml`. Use the `template_entry` as the format reference:

```yaml
- version: "0.X.Y"
  date: "YYYY-MM-DD"
  branch: "<current-branch-name>"
  focus: [feature, bugfix, refactor, infrastructure, documentation, stabilization]
  summary: "<one-line summary>"
<!-- tracker:beads -->
  beads: [bead-id-1, bead-id-2]
<!-- /tracker:beads -->
  backend:
    - "added: description"
    - "fixed: description"
  frontend:
    - "changed: description"
  infra:
    - "added: description"
  docs:
    - "added: description"
```

- Omit area keys that have no changes (don't write empty lists)
- Prefix each bullet with `added:`, `changed:`, or `fixed:`
- **Lint:** Run `yq '.' .claude/changelog.yaml > /dev/null` to validate YAML
- **Verify:** Run `yq '.entries[0].summary' .claude/changelog.yaml` to confirm
- **If no features/fixes completed:** mark completed with "No changelog entries needed"

### Task 6: Update Context Docs

Check if this session changed any source code paths and update the corresponding `.claude/*.md` file:

| Changed path | Update |
|-------------|--------|
| Models, migrations, schemas | `data-model.md` |
| API routes, new endpoints | `backend.md` |
| Dependencies (package.json, pyproject.toml, etc.) | `architecture.md` Technology Decisions |
| Directory structure | `architecture.md` Directory Structure |
| Pages, components, UI | `frontend.md` |
| Dev tools, scripts | `architecture.md` Developer Tools |

Also review open (non-`[RESOLVED]`) entries in `.claude/enhancements.md` and apply fixes to the target docs. After applying, mark entries `[RESOLVED]`.

- **If no changes:** mark completed with "No context doc updates needed"

### Task 7: Git Commit & Push

- **NEVER commit directly to `main`.** All work MUST be on a feature branch.
  - If on `main`, create a branch first: `git checkout -b feature/work-YYYYMMDD-<short-description>`
- Run `git status` to check for uncommitted changes
- Stage and commit using Conventional Commits: `feat:`, `fix:`, `refactor:`, `docs:`, `test:`, `chore:`
<!-- tracker:beads -->
- Reference bead IDs in commit messages: `feat: add auth flow [BD-12]`
- Run `bd sync` to sync beads (**never on main** — use `bd sync --no-push` if on main)
<!-- /tracker:beads -->
<!-- tracker:github -->
- Reference issue numbers in commit messages: `feat: add auth flow (#12)`
<!-- /tracker:github -->
- Run `git pull --rebase` to catch remote changes
- Run `git push -u origin <branch>`
- **Critical:** Work is not complete until push succeeds. If push fails, resolve and retry.
- Verify: `git status` must show "working tree clean"
- **Do NOT create a PR automatically.** Only create when explicitly asked.

### Task 8: Session Summary & Handoff

**Prepend** a new entry to the top of the `entries:` list in `.claude/handoff.yaml`. Use the `template_entry` as the format reference:

```yaml
- date: "YYYY-MM-DD HH:MM UTC"
  branch: "<current-branch-name>"
  focus: [feature, bugfix, refactor, infrastructure, documentation, stabilization]
  completed:
    - "item-id: what was accomplished"
  discovered:
    - "item-id: new work filed this session"
  in_progress:
    - "item-id: current state of partial work"
  blockers:
    - "item-id: what's stuck and why"
  next_steps:
    - "item-id: what to do next, in priority order"
  epic_progress: "epic-id XX% → YY%"
  commits: ["abc1234", "def5678"]
  token_usage:
    total_output: 15000
    beads:
      - id: "item-id"
        type: "feature"
        planning: {output: 2000, turns: 8}
        implementation: {output: 13000, forecast: 12000, turns: 35}
```

- Omit keys that are empty (don't write empty lists)
- Omit `token_usage` entirely for ad-hoc sessions
- **Lint:** Run `yq '.' .claude/handoff.yaml > /dev/null` to validate YAML
- **Verify:** Run `yq '.entries[0].date' .claude/handoff.yaml` to confirm
- Display the summary inline so the user sees it immediately
- End with: "Ready to resume. Next session: [specific task] (see issue <id>)"

### Task 9: Retro (recommended)

Ask the user these questions and wait for responses:

1. **What went well this session?** — Reinforce good patterns.
2. **What burned time?** — Capture as a follow-up work item or enhancement in `.claude/enhancements.md`.
3. **What should never happen again?** — If actionable, add as a CORRECT/WRONG pattern in `rules/development-standards.md`. Do NOT modify `rules/workflow.md` — that file is kit-managed and will be overwritten by updates.
<!-- tracker:beads -->
4. **Were any beads underspecified when you started implementing?** — Note the gap in `.claude/enhancements.md` with a suggested improvement to the readiness checklist.
5. **Were any effort forecasts significantly off?** — Note the variance in `.claude/enhancements.md` so sizing calibration can be reviewed.
<!-- /tracker:beads -->
<!-- tracker:github -->
4. **Were any issues underspecified when you started implementing?** — Note the gap in `.claude/enhancements.md`.
5. **Were any effort estimates significantly off?** — Note the variance in `.claude/enhancements.md`.
<!-- /tracker:github -->
<!-- tracker:none -->
4. **Was any context missing when you started?** — Note in `.claude/enhancements.md`.
<!-- /tracker:none -->

### Task 10: Update Environment Health Checks

If this session added, removed, or changed infrastructure (new service, new port, new dependency, docker-compose changes, new .env variables):

1. Read the **Environment Health Checks** table in `.claude/architecture.md`
2. Update it to reflect the current state:
   - Add rows for new services (with check command + expected output)
   - Remove rows for decommissioned services
   - Update check commands if ports or endpoints changed
3. Update the "Local Development" commands if startup steps changed

This ensures `/leroy` and `/gogogo` check the right services in future sessions.

- **If no infrastructure changes:** mark completed with "No env check updates needed"

### Task 11: Improve Session Startup (optional)

Evaluate if anything learned during this session should improve `/gogogo` or `/leroy`:
- New context files that should be loaded at startup
- Additional checks that would have been helpful
- Environment variables or dependencies that caused issues

If improvements are identified, note them in `.claude/enhancements.md` for review.
- **If no improvements identified:** mark completed with "No startup updates needed"
