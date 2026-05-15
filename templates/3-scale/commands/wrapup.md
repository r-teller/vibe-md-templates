---
description: Full session wrapup — verify, commit, update work items, handoff with progress, retro
tier: scale
version: 2.2.0
created: 2026-03-21
changelog:
  - 2.2.0 (2026-05-03): Task 3c — split per-bead and coordinate-phase metrics flush so multi-bead planning cost is no longer silently dropped at wrapup
  - 2.1.0 (2026-04-25): Wrap token-tracking flush in metrics:on blocks; upgrade to status-check + jq metrics.jsonl flush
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
- Add plan context as comments on relevant beads: `bd comments add <id> "Plan context: <summary>"`
<!-- /tracker:beads -->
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
- **Add comments:** `bd comments add <id> "<note>"` with implementation details or decisions made
- **Validate effort forecasts:** `bd comments add <id> "Effort: forecast=N actual=N"` — compare estimated vs actual
- **If no beads changed:** mark completed with "No beads to update"

### Task 3b: Validate Beads

For each bead created or touched this session, run the readiness checklist:
- [ ] `bd lint <id>` — no warnings (acceptance criteria, required sections)
- [ ] **Effort Forecast: per-phase breakdown** present (plan/implement/test minimum + Total + Confidence) per `work-item-templates.md` Effort Forecast contract — single-number forecasts must be revised before the item can reach `triage:ready`
- [ ] Priority assigned
- [ ] Epic parent assigned (or justified as standalone)
- [ ] Dependencies set if sequencing matters

Then:
- **Assign orphaned beads** to existing epics using `bd dep add <bead-id> <epic-id> -t parent-child`
- If no existing epic fits, evaluate whether a new epic is warranted (3+ related orphans) or leave as standalone
- Run `bd epic status` to verify epic health after assignments
- **If no beads created or touched:** mark completed with "No beads to validate"

<!-- metrics:on -->
### Task 3c: Finalize Token Tracking

Review `.claude/tmp/{session_id}.json` and finalize token data:

1. **Check per-bead tracking status** for each unique `bead_id` in `worked_beads` whose `phase` is NOT `coordinate`:
   `.claude/hooks/token-tracking.sh status --bead <bead-id> --json`
1b. **Check coordinate tracking status** if any `worked_beads` entry has `phase: coordinate`:
   `.claude/hooks/token-tracking.sh status --coordinate --session <session_id> --json`
   Coordinate segments live in a SEPARATE file (`~/.claude/.token_tracking/coordinate.<session-id>.json`) and are NOT returned by per-bead status queries. Skipping this step silently drops the planning cost for every multi-bead sprint.
   **If the hook exits non-zero with `No coordination tracking for session ...`** — the tracker recorded a coordinate phase but the coordinate file is missing (rare; deleted between tracking and wrapup). Log a warning in the wrapup report, mark `metrics_written: true` on each affected `worked_beads` entry to prevent flush retries on idempotent reruns, and skip step 6b. The data is unrecoverable.
2. **If `active_phase` is null** — properly stopped. Proceed to step 4.
3. **If `active_phase` is not null** — orphan. Run:
   `.claude/hooks/token-tracking.sh stop --bead <bead-id> --json`
   For an orphaned coordinate session, run instead:
   `.claude/hooks/token-tracking.sh stop --coordinate --session <session_id> --json`
   Mark all segments from this stop as `orphaned: true` in metrics.jsonl. Warn in wrapup report.
4. **Set stopped timestamps** on all open `worked_beads` entries.
5. **Add effort comments** to any beads missing them via `bd comments add`. Coordinate segments do NOT get per-bead effort comments — the cost is shared across `beads_in_scope`.
6. **Append to `.claude/metrics.jsonl`** — handle per-bead segments (6a) and coordinate segments (6b) separately. **Always pipe through `jq -c`** to guarantee valid JSON.

**6a. Per-bead segments** — one JSON line per segment in `sessions[<session_id>].segments` from the per-bead status/stop output, where `metrics_written: false`:
   ```bash
   jq -n -c \
     --arg bead_id "..." \
     --arg session_id "..." \
     --arg issue_type "..." \
     --arg issue_size "..." \
     --arg cynefin_domain "..." \
     --arg phase "..." \
     --arg origin "..." \
     --arg branch "..." \
     --argjson forecast_output N_OR_NULL \
     --argjson forecast_turns N_OR_NULL \
     --argjson actual_output N \
     --argjson actual_input N \
     --argjson cache_read N \
     --argjson cache_create N \
     --argjson turns N \
     --arg started "ISO" \
     --arg stopped "ISO" \
     --arg bead_created_at "YYYY-MM-DD" \
     --argjson bead_closed false \
     --argjson priority N_OR_NULL \
     --arg parent_epic "STRING_OR_EMPTY" \
     --arg discovered_from "STRING_OR_EMPTY" \
     --argjson orphaned false \
     '{schema_version:1, bead_id:$bead_id, session_id:$session_id,
       issue_type:$issue_type, issue_size:$issue_size, cynefin_domain:$cynefin_domain, phase:$phase,
       origin:$origin,
       beads_in_scope:[], allocation_method:null,
       branch:$branch, forecast_output_tokens:$forecast_output, forecast_turns:$forecast_turns,
       actual_output_tokens:$actual_output, actual_input_tokens:$actual_input,
       actual_cache_read_tokens:$cache_read, actual_cache_create_tokens:$cache_create,
       turns:$turns, started:$started, stopped:$stopped, orphaned:$orphaned,
       bead_created_at:$bead_created_at, bead_closed:$bead_closed, priority:$priority,
       parent_epic:(if $parent_epic == "" then null else $parent_epic end),
       discovered_from:(if $discovered_from == "" then null else $discovered_from end),
       timestamp:(now | strftime("%Y-%m-%dT%H:%M:%SZ"))}' \
     >> .claude/metrics.jsonl
   ```
   - `issue_size`: the bead's size label (`small`, `medium`, `large`, or `null` if unlabeled)
   - `origin`, `bead_created_at`, `priority`, `parent_epic`, `discovered_from`: read directly from the matching `worked_beads` entry in the session tracker (see `rules/workflow-execution.md` Session Tracker `worked_beads` Schema). Pass an empty string for `parent_epic` / `discovered_from` when the tracker entry is `null` — the jq expression maps `""` back to `null`.
   - `bead_closed`: `true` only if `bd close <id>` ran for this bead this session (final record per bead). False otherwise.
   - For orphaned segments: set `orphaned: true`
   - After appending, flip `metrics_written: true` in session tracker (idempotent reruns)

**6b. Coordinate segments** — for each segment in the coordinate status/stop output's `segments` array, write ONE record per bead in that segment's `beads_in_scope`. Each record stores the FULL segment cost; analytical queries divide by `len(beads_in_scope)` at read time using `allocation_method: "equal_split"`.

   **Identifying `beads_in_scope` per segment:** the coordinate file's top-level `beads` field tracks only the LATEST `start --coordinate --beads` invocation, so for multi-sprint sessions it does not describe earlier segments. Recover per-segment scope from the `worked_beads` entries in the session tracker — each segment's `started` timestamp matches the corresponding tracker entries' `started` field (within seconds). The tracker entry's `beads_in_scope` field is authoritative per segment.

   ```bash
   # For each coordinate segment, for each bead in scope, write one record:
   jq -n -c \
     --arg bead_id "<bead-from-scope>" \
     --arg session_id "..." \
     --arg issue_type "..." \
     --arg issue_size "..." \
     --arg cynefin_domain "..." \
     --arg branch "..." \
     --argjson actual_output N \
     --argjson actual_input N \
     --argjson cache_read N \
     --argjson cache_create N \
     --argjson turns N \
     --arg started "ISO" \
     --arg stopped "ISO" \
     --arg bead_created_at "YYYY-MM-DD" \
     --argjson priority N_OR_NULL \
     --arg parent_epic "STRING_OR_EMPTY" \
     --argjson scope '["bead-1","bead-2",...]' \
     '{schema_version:1, bead_id:$bead_id, session_id:$session_id,
       issue_type:$issue_type, issue_size:$issue_size, cynefin_domain:$cynefin_domain,
       phase:"coordinate", origin:"committed",
       beads_in_scope:$scope, allocation_method:"equal_split",
       branch:$branch, forecast_output_tokens:null, forecast_turns:null,
       actual_output_tokens:$actual_output, actual_input_tokens:$actual_input,
       actual_cache_read_tokens:$cache_read, actual_cache_create_tokens:$cache_create,
       turns:$turns, started:$started, stopped:$stopped, orphaned:false,
       bead_created_at:$bead_created_at, bead_closed:false, priority:$priority,
       parent_epic:(if $parent_epic == "" then null else $parent_epic end),
       discovered_from:null,
       timestamp:(now | strftime("%Y-%m-%dT%H:%M:%SZ"))}' \
     >> .claude/metrics.jsonl
   ```
   - `forecast_output_tokens` / `forecast_turns`: always `null` for coordinate (planning cost is observed, not forecasted).
   - `bead_closed`: always `false` for coordinate records (closing happens at the per-bead final segment, not at the shared planning step).
   - `discovered_from`: always `null` for coordinate (the coordinate phase plans committed work, not discovered).
   - The `--argjson scope` array MUST match the segment's actual scope, not the tracker's latest `beads` field.
   - After appending, flip `metrics_written: true` on every matching `worked_beads` coordinate entry in the session tracker.
7. **Verify flush** — run: `tail -50 .claude/metrics.jsonl | jq -r '.bead_id' | sort -u` and confirm every bead from `worked_beads` appears. **Additionally**, if any `worked_beads` entry had `phase: coordinate`, run `tail -50 .claude/metrics.jsonl | jq -r 'select(.phase == "coordinate") | "\(.bead_id) \(.started)"' | sort -u` and confirm one record per (bead × coordinate-segment-start). If any are missing, the flush is incomplete — go back to step 6 (a or b as applicable).
8. **Delete** `.claude/tmp/{session_id}.json` after metrics are written
- **If no session tracker** (ad-hoc session): mark completed with "No session tracker — ad-hoc session"
<!-- /metrics:on -->
<!-- /tracker:beads -->
<!-- tracker:none -->
### Task 3: Work Status Notes

Review what was accomplished and what remains:
- Note completed items for the handoff
- Note any discovered work or follow-up tasks
- Record any decisions made during the session

### Task 3b: Validate Work Items

For each work item created or touched this session, run the readiness checklist (per `work-item-templates.md`):
- [ ] Acceptance criteria are explicit and testable
- [ ] **Effort Forecast: per-phase breakdown** present (plan/implement/test minimum + Total + Confidence) per `work-item-templates.md` Effort Forecast contract — single-number forecasts must be revised before the item is considered ready
- [ ] Priority assigned (P0/P1/P2/P3 or equivalent)
- [ ] Parent epic / theme assigned (or justified as standalone)
- [ ] Dependencies / sequencing notes recorded if order matters

Then:
- Capture any items still missing the per-phase forecast in `.claude/enhancements.md` so they can be repaired before pickup
- Note orphaned items (no parent epic, no clear theme) in the handoff `next_steps` for triage
- **If no work items created or touched:** mark completed with "No work items to validate"

<!-- metrics:on -->
### Task 3c: Finalize Token Tracking

If token tracking was started:
1. `.claude/hooks/token-tracking.sh status --bead <work-id> --json` — check if properly stopped
2. If `active_phase` is not null: `.claude/hooks/token-tracking.sh stop --bead <work-id> --json` — mark orphaned
3. Append to `.claude/metrics.jsonl` using the `jq -n -c` template (see beads Task 3c above for schema)
4. Delete `.claude/tmp/{session_id}.json`
- **If no session tracker:** mark completed with "Ad-hoc session"
<!-- /metrics:on -->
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
<!-- metrics:on -->
  token_usage:
    metrics_file: ".claude/metrics.jsonl"
    beads_tracked: ["item-id-1", "item-id-2"]
<!-- /metrics:on -->
```

- Omit keys that are empty (don't write empty lists)
<!-- metrics:on -->
- `token_usage` references metrics.jsonl for detailed per-bead data; handoff only lists which beads were tracked
- Omit `token_usage` entirely for ad-hoc sessions
<!-- /metrics:on -->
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
