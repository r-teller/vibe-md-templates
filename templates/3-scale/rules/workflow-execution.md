# Workflow: Execution

Purpose: How to implement work — branching, claiming work items, writing code, committing, and creating pull requests.

> **Terminology for this project:**
> <!-- tracker:beads -->
> "Work item" / "item" / "issue" throughout this file refers to a **bead** — managed via the beads (`bd`) CLI.
> <!-- /tracker:beads -->
> <!-- tracker:none -->
> "Work item" / "item" / "issue" throughout this file refers to a tracked unit of work recorded in `handoff.yaml` `next_steps` (no formal tracker is configured).
> <!-- /tracker:none -->

Use this file **during implementation**. It is the primary reference while you
are actively writing code. It covers the claim/execute checklists, branching
conventions, commit standards, and pull request creation. Do not use this file
for scoping or planning work — see `workflow-planning.md` for that.

---

## Confirmation Gates (Publication Intent)

Some actions take work from "private/local" to "the team is being asked to look at this, react to it, or merge it." These are publication events. They ALWAYS require explicit user confirmation before execution, regardless of any standing autonomy instruction. Other shared-state operations (routine pushes, syncs, backups) are NOT gated — they are how work moves through the normal workflow without unnecessary friction.

The test is **publication intent**: does this action signal to the team "review this / approve this / take action on this"? If yes, gate. If it's storage/sync/backup, don't.

### What's gated, what isn't

| Action | Gated? | Why |
|--------|--------|-----|
| Edit / Write / Read files | No | Local |
| `git add`, `git commit` | No | Local |
| Run tests, linters, build | No | Local |
| Update local work-item state | No | Local |
| `git push` to a feature branch (any number of times) | **No** | Storage/sync; the branch is just where the work lives until a PR points at it |
| `git push --force` (any branch) | **Yes** | Destructive; can overwrite others' commits |
| `git push` to `main` / protected branch | **Yes** | Bypasses PR review entirely |
<!-- tracker:beads -->
| `bd sync` / `bd dolt push` | No | Routine sync of shared work-tracking DB |
<!-- /tracker:beads -->
| `gh pr create` (including `--draft`) | **Yes** | The publication event |
| `gh pr ready` (lift draft → ready) | **Yes** | Same publication event, different command |
| `gh pr edit` (title or body changes) | **Yes** | Visible change to a public artifact |
| `gh pr comment` / `gh pr review` | **Yes** | Visible action; may notify others |
| `gh pr merge` | **Yes** | Often the user does this via UI; if you do it, ask |
| `gh pr close` / `gh pr reopen` | **Yes** | Visible state change, easy to do by accident |
| `gh issue create` / `gh issue comment` | **Yes** | Same publication intent as PR comments |
| Slack / email / external mutating APIs | **Yes** | Visible to others, often irreversible |
| Deploys, service restarts | **Yes** | External-state side effects |

### Procedure (end-of-request rhythm)

The natural unit for confirmation is the **request**, not the commit or push. Inside one request you may make many local commits and many feature-branch pushes — all proceed under autonomy. The gate fires once, at the end of the request, when you're handing back control:

1. **Finish the requested work.** Local edits, commits, tests, and feature-branch pushes happen freely.
2. **Summarize what was done.** What changed, what was verified, what is on the branch (and on origin if pushed).
3. **Check PR state.**
   - **No PR yet for this branch:** Ask: *"Work for [request] is done. Want me to open the PR?"* Wait for approval before `gh pr create`.
   - **PR already exists for this branch:** Ask: *"Work for [request] is done. N new commits since the PR was opened. Want me to update the PR title/body to reflect the new work?"* Wait for approval before `gh pr edit`.
4. **Wait** for explicit approval before each gated action. Approval for one gated action does NOT carry to the next. If the user approves "open the PR," that does not also approve `gh pr merge`.

### Post-PR updates (full template re-review)

When the user approves a post-PR update, do a **full review of `.github/PULL_REQUEST_TEMPLATE.md` against cumulative work-since-PR**, not just an append:

1. Re-read the PR template.
2. Re-read the current PR (`gh pr view <num> --json title,body`).
3. Walk every template section. Decide which need updating:
   - **Title**: Keep if work still fits the original framing (e.g., original "ship apples" + new "ship fuji apples" — title still accurate). Update if scope materially shifted (e.g., original "ship apples" + new "ship oranges" — title becomes "ship apples and oranges").
   - **Summary** / **Changes** / **Files Changed table** / **Beads** / **Test Plan**: Update each section that the new commits affect.
4. Present the proposed title + body diff to the user.
5. After approval, run `gh pr edit --title ... --body ...`.

This is a fuller pass than a one-line append because the PR is the team's view of what this work is. Drift between the PR description and the actual diff is misleading — fix it whenever new work lands.

### Autonomy instructions do not authorize gated actions

A standing instruction like "work without stopping for clarifying questions" is **scope authorization** — approval to take judgment calls about approach, file structure, naming, sequencing, and similar local decisions. It is NOT push-to-protected, force-push, PR-create, PR-edit, PR-merge, or external-post authorization. Treat the gate as durable across the whole session unless the user explicitly says "and you can [specific gated action] without asking" — those words must be present.

If the user says "ship it," that is approval for that one gated action in the immediate conversation context. It does not stand for the rest of the session.

### Why this gate exists

Procedural step lists (e.g., the **Pull Requests** section below) describe the eventual flow from local work to merged PR. They do NOT authorize chaining the public steps without a user checkpoint. The default is: pause at the publication boundary every time, even when the workflow file lists the next step.

The most common failure mode is treating "the workflow says to create the PR next" as permission to create the PR next. The workflow describes what eventually happens; the user decides when each publication event happens.

---

## Branching Strategy

All work is done on feature branches that are merged to `main` via pull request.

### Branch Naming Convention

Create branches with a unique work ID and short description:

```
<type>/<work-id>-<short-description>
```

Types: `feature`, `fix`, `chore`, `docs`, `refactor`

Work ID format: `work-YYYYMMDD-HHMM` (timestamp-based, or sequential number)

Examples:
- `feature/work-20260323-canvas-engine`
- `fix/work-20260323-collision-bug`
- `chore/work-20260323-cleanup-imports`

### Starting a Work Session

1. **Create the work branch:**
   ```bash
   # Generate a unique work ID (use timestamp or sequential number)
   WORK_ID="work-$(date +%Y%m%d-%H%M)"
   git checkout -b feature/${WORK_ID}-<description>
   ```

2. **Associate work items with this branch:**
   - Update items to `in_progress` as you work on them
<!-- tracker:beads -->
   - Any new issues discovered during work are linked via `bd create ... --discovered-from <current-id>`
<!-- /tracker:beads -->
<!-- tracker:none -->
   - Any new work discovered during work is appended to `handoff.yaml` `next_steps` with a "discovered while working on X" annotation
<!-- /tracker:none -->

### During Development

- Make atomic commits as work progresses
- Reference work items in commit messages with `Closes: <id>` (or the item's title for `none`)
- Create new work items for bugs/gaps discovered during development

---

## Claim and Execute

### Start Checklist — before writing any code:

- [ ] Item is `triage:ready` (if not, enrich first)
<!-- tracker:beads -->
- [ ] `bd update <id> -s in_progress` (skip if plan-only refinement — item stays open)
<!-- /tracker:beads -->
<!-- tracker:none -->
- [ ] Mark the item as in-progress in `handoff.yaml` (move to `in_progress` array)
<!-- /tracker:none -->
<!-- metrics:on -->
<!-- tracker:beads -->
- [ ] `bd comments add <id> "Effort tracking: started at turn ~N, session <session-id>"`
<!-- /tracker:beads -->
- [ ] `"$(git rev-parse --show-toplevel)/.claude/hooks/token-tracking.sh" start --bead <id> --phase plan --session <session-id>`
- [ ] Update `.claude/tmp/{session_id}.json` — add work item entry to `worked_beads` array (see schema below)
<!-- /metrics:on -->
- [ ] Verify Effort Forecast exists on the item (see below)
<!-- tracker:beads -->
- [ ] Read item description (`bd show <id>`) and capture: `priority`, `parent_epic`, `bead_created_at`, `discovered_from`
<!-- /tracker:beads -->
<!-- tracker:none -->
- [ ] Read item description (from `handoff.yaml` entry) and capture: priority, parent epic if any, creation date, originating context
<!-- /tracker:none -->
- [ ] Load context files referenced in the item

> **STOP.** Do not open any file for editing until every box above is checked.
> Every item is a command — if you can't copy-paste it, the checklist is broken.

### Verify Effort Forecast

Before transitioning to implementation, verify the work item has a **per-phase** Effort Forecast. Per-phase estimates that sum to a total give clean apples-to-apples comparison at close time.
<!-- metrics:on -->
Bead totals match what `token-tracking.sh status` reports, and single-number forecasts that conflate phases produce 3-25× false-overrun signals when compared against per-phase actuals.
<!-- /metrics:on -->

1. Read the work item's description (`bd show <id>` for beads) and check for the `Effort Forecast:` section. It must list each expected phase (typical: plan, implement, test) plus a Total line.
2. If missing or single-number-only (e.g. item created before this convention), add a per-phase forecast now:
<!-- tracker:beads -->
   ```bash
   bd comments add <id> "Effort Forecast (revised):
   - Plan: ~N turns, ~N tokens (rationale: e.g. reads 2 files for context)
   - Implement: ~N turns, ~N tokens (rationale: type+size historical average)
   - Test: ~N turns, ~N tokens (rationale: e.g. pytest + likely 1-2 fix iterations)
   - Total: ~N turns, ~N tokens
   - Confidence: low/medium/high"
   ```
<!-- metrics:on -->
   The "type+size historical average" rationale comes from `.claude/metrics.jsonl` — see the jq query below for how to derive per-phase averages by issue_type and issue_size.
<!-- /metrics:on -->
<!-- /tracker:beads -->
<!-- tracker:none -->
   Append the per-phase forecast to the work item's description in `handoff.yaml` `next_steps` or your tracking doc:
   ```
   Effort Forecast (revised):
   - Plan: ~N turns, ~N tokens (rationale)
   - Implement: ~N turns, ~N tokens (rationale)
   - Test: ~N turns, ~N tokens (rationale)
   - Total: ~N turns, ~N tokens
   - Confidence: low/medium/high
   ```
<!-- /tracker:none -->
<!-- metrics:on -->
3. Record the **summed total** as `forecast_output_tokens` and `forecast_turns` in the session tracker's `worked_beads` entry. Do not record per-phase forecasts separately in the tracker — they live in the item's description; only the total goes to the tracker for end-of-item comparison.

Consult `.claude/metrics.jsonl` for per-phase historical averages by issue_type/issue_size in one call. The query below groups by phase, so the output gives you the inputs to each line of the forecast:

```bash
jq -s '
  map(select(.issue_type == "feature" and .issue_size == "medium"))
  | group_by(.phase)
  | map({
      phase: .[0].phase,
      avg_turns: (map(.turns) | add / length),
      avg_output: (map(.actual_output_tokens) | add / length),
      samples: length
    })
' .claude/metrics.jsonl
```

To forecast a total: sum the `avg_turns` and `avg_output` across the phases the item will exercise (typically plan + implement + test). Adjust per-phase estimates up if context-loading is heavy (plan), tests are likely to need iteration (test), or the implementation crosses contract layers (implement).

Forecasts are compared against actuals in metrics.jsonl at wrapup, both per-phase and at the item-total level. Accuracy improves as data accumulates.
<!-- /metrics:on -->

<!-- metrics:on -->
### Session Tracker `worked_beads` Schema

Each entry in the session tracker's `worked_beads` array is an object:

```json
{
  "bead_id": "proj-x08.28",
  "issue_type": "bug",
  "issue_size": "small",
  "cynefin_domain": "clear",
  "phase": "plan",
  "origin": "committed",
  "priority": 1,
  "parent_epic": "proj-x08",
  "discovered_from": null,
  "bead_created_at": "2026-03-28",
  "first_claimed_at": "2026-03-28T10:00:00Z",
  "forecast_output_tokens": null,
  "forecast_turns": null,
  "started": "2026-03-28T00:00:00Z",
  "stopped": null,
  "bead_closed": false,
  "metrics_written": false
}
```

- `cynefin_domain`: from `cynefin:*` label on the bead (`clear`, `complicated`, `complex`, `chaotic`, `disorder`). Null if unlabeled.
- `phase`: one of `coordinate`, `plan`, `discover`, `implement`, `test`, `fix` — see Phase Definitions below and `.claude/schemas/metrics.schema.json`

### Phase Definitions

| Phase | Starts when | Covers | Ends when |
|-------|-------------|--------|-----------|
| **coordinate** | Multiple beads selected for a sprint | Navigator survey, sequencing, presenting plan | User confirms plan |
| **plan** | Single bead claimed | Reading `bd show`, loading context files, verifying forecast | First file opened for editing |
| **discover** | Unknown encountered mid-bead requiring investigation | Researching, reading docs/code, validating assumptions | Findings captured, approach decided |
| **implement** | First file opened for editing | Writing production code AND writing test code | Last file written |
| **test** | Running verification commands | `pytest`, `tsc --noEmit`, manual AC verification | All checks pass, or failures identified requiring code changes |
| **fix** | Test/verification failure requires code changes | Editing code to resolve failures | Fix applied, ready to re-verify (transition back to `test`) |

**Typical flow:** `plan` → `implement` → `test` → done.
If tests fail: `test` → `fix` → `test` → done.
If unknowns surface: `plan` → `discover` → `implement` → `test` → done.

**Key boundary — implement vs test:** Writing tests is `implement`. Running tests is `test`. The phase transition happens when you stop editing files and start executing verification commands.

- `origin`: from session tracker arrays — `committed_beads` → `"committed"`, `carryover_beads` → `"carryover"`, `added_beads` → `"added"`, `discovered_beads` → `"discovered"`
- `priority`, `parent_epic`, `bead_created_at`, `discovered_from`: captured from `bd show` at claim time
- `first_claimed_at`: timestamp of `bd update -s in_progress`. If already in_progress from prior session, use earlier timestamp. Null for plan-only work.
- Fields not stored per-entry (`schema_version`, `session_id`, `branch`, `timestamp`) come from session tracker top-level at wrapup flush.

### Coordinate Phase

When multiple beads are selected for a sprint:

1. `token-tracking.sh start --coordinate --beads <id1>,<id2>,... --session <session-id>`
2. Run navigator survey, build sequenced plan, present to user
3. User confirms plan
4. `token-tracking.sh stop --coordinate --session <session-id>`
5. Write one worked_beads entry per bead in the batch with `phase: "coordinate"`,
   `beads_in_scope: [all bead IDs]`, `allocation_method: "equal_split"`
6. Freeze `committed_beads` and `carryover_beads` arrays

The `--coordinate` flag signals batch planning mode. `--beads` lists all beads being planned.
Token costs are split equally across beads_in_scope at query time.

If a single bead is selected: skip coordinate, go directly to plan.

### Phase Transitions

When work shifts phase mid-bead, stop the current phase and start the new one:

- `plan` → `implement`: after loading context, before first file edit
- `implement` → `test`: after last file write, before first pytest/tsc invocation
- `test` → `fix`: test failure requires code changes
- `fix` → `test`: fix applied, re-running verification

1. `token-tracking.sh stop --bead <id>`
2. Update session tracker: set `stopped` on current worked_beads entry
3. `token-tracking.sh start --bead <id> --phase <new-phase> --session <session-id>`
4. Append new worked_beads entry with the new phase and fresh `started` timestamp

This gives per-phase effort visibility without losing the bead-level rollup.

### Bead Transitions

When moving from one bead to the next within a sprint:

1. Stop tracking on current bead: `token-tracking.sh stop --bead <current-bead-id>`
2. Update session tracker: set `stopped` on current worked_beads entry
3. Start tracking on next bead: `token-tracking.sh start --bead <next-bead-id> --phase plan --session <session-id>`
4. Append new worked_beads entry for the next bead

This applies whether the current bead is being closed or paused (e.g. blocked, waiting for user input).

### Mid-Sprint Scope Changes

When the user requests dropping or swapping committed work:

1. **Drop**: move bead to session tracker `decommitted_beads`. Log: `{"action": "drop", "bead_id": "...", "reason": "...", "turn": N}` to `commitment_changes`.
2. **Swap**: log drop + add as two `commitment_changes` entries. Dropped bead goes to `decommitted_beads`, replacement goes to `added_beads`.
3. `committed_beads` stays frozen — it is the historical record of what was originally planned.

### Plan-Only Work

When the user asks to refine or spec a bead without implementing:

1. `token-tracking.sh start --bead <id> --phase plan --session <session-id>`
2. Read code, fill spec sections, write AC, size the bead, set triage state
3. `token-tracking.sh stop --bead <id>`
4. Bead stays open — not claimed with `bd update -s in_progress`
5. Append worked_beads entry with `phase: "plan"`, `bead_closed: false`

This is valid sprint work. The bead moves toward triage:ready
but is not committed for implementation this sprint.
<!-- /metrics:on -->

### End Checklist — after all Acceptance Criteria checklist items pass:

- [ ] Tests written per item's Testing Strategy — diff each listed test case against actual test files before closing
- [ ] Automated verification passes (pytest, linter, type checker)
- [ ] Manual verification of each Acceptance Criteria item confirmed
<!-- metrics:on -->
- [ ] Verify tracking is clean: `"$(git rev-parse --show-toplevel)/.claude/hooks/token-tracking.sh" status --bead <id> --json` — confirm `active_phase` is null. If not, run `stop --bead <id>` and note the orphan.
<!-- tracker:beads -->
- [ ] `bd comments add <id> "Token effort: plan=N impl=N test=N fix=N total=N turns=N forecast=N"`
<!-- /tracker:beads -->
<!-- tracker:none -->
- [ ] Append a token effort note to the item's description in `handoff.yaml`: `"Token effort: plan=N impl=N test=N fix=N total=N turns=N forecast=N"`
<!-- /tracker:none -->
<!-- /metrics:on -->
<!-- tracker:beads -->
- [ ] `bd close <id>`
<!-- /tracker:beads -->
<!-- tracker:none -->
- [ ] Mark the item as completed in `handoff.yaml` (move from `in_progress` to `completed` for the current entry)
<!-- /tracker:none -->
<!-- metrics:on -->
- [ ] Set `bead_closed: true` on the final worked_beads entry for this item
<!-- /metrics:on -->
- [ ] Commit includes `Closes: <id>` in message (for `none`: reference the item's title or stable identifier)

<!-- metrics:on -->
> Note: The structured metrics.jsonl record is written at wrapup, not here. The `token-tracking.sh stop` output is captured for the effort comment and stored in the session tracker until wrapup appends it to `.claude/metrics.jsonl`.
<!-- /metrics:on -->

**When presenting a plan to the user**, include claim as step 0 and
close with effort as the final step. Plans without these steps are
incomplete.

---

## Issue Statuses

| Status | Meaning |
|--------|---------|
| `open` | Ready to start (default) |
| `in_progress` | Currently being worked on |
| `blocked` | Waiting on dependency or external factor |
| `deferred` | Postponed for later |
| `closed` | Completed |

## Execution Order

When implementing features, follow this order to minimize rework:

1. **Schema/data model** — migrations, model definitions
2. **API/service layer** — endpoints, route handlers
3. **Business logic** — service functions, validation
4. **Tests** — unit, integration, E2E
5. **Documentation** — update context files, API docs
6. **Frontend/UI** — consume the API, build the interface

## Handling Blocked Work

If work is blocked by an external factor:

<!-- tracker:beads -->
```bash
bd update AES-42 --status blocked
bd comments add AES-42 "Waiting on API team for endpoint spec"
# Issue won't appear in `bd ready` until unblocked
bd update AES-42 --status open  # Unblock when ready
```
<!-- /tracker:beads -->
<!-- tracker:none -->
Move the item from `in_progress` to `blockers` in `handoff.yaml` with the reason inline:

```yaml
blockers:
  - "auth endpoint: waiting on API team for endpoint spec"
```

When unblocked, move it back to `in_progress` (or `next_steps` if not yet claimed) and remove the blocker entry.
<!-- /tracker:none -->

## Reopening Closed Issues

<!-- tracker:beads -->
```bash
bd reopen AES-42 --reason "Bug reappeared after deploy"
```
<!-- /tracker:beads -->
<!-- tracker:none -->
Append a new entry to `handoff.yaml` `next_steps` with a "reopened: <reason>" annotation. The original closure stays in the historical entry; the new entry is the active one.
<!-- /tracker:none -->

## During Execution

- Execute each item in logical order
- Create commits as work progresses (see Commits section below)
- **Verify before closing:** After implementing an item, run the verification steps from its Acceptance Criteria and Testing Strategy sections before marking it done. At minimum:
  1. Run the project's test suite (if tests exist)
  2. Run the type checker / linter (if applicable)
  3. Manually verify each Acceptance Criteria checklist item can be confirmed
  4. If any check fails, fix the issue before closing the item
- Close items only after verification passes
- If blocked, set status to `blocked` and add a comment explaining why

## Work Discovery

When you discover unrelated issues during execution (broken tests, bugs, tech debt), **capture them immediately** rather than ignoring:

<!-- tracker:beads -->
```bash
bd create "Fix broken auth tests" --type bug --discovered-from <current-bead-id>
bd create "Refactor duplicated validation logic" --type chore --discovered-from <current-bead-id>
```

**`--discovered-from` is required for all bugs.** It traces the defect back to the item whose implementation introduced it. For features and chores, `--discovered-from` is recommended but optional.
<!-- /tracker:beads -->
<!-- tracker:none -->
Append entries to `handoff.yaml` `discovered` (within the current session entry) AND to `next_steps` for follow-up. Annotate with the originating context inline:

```yaml
discovered:
  - "Fix broken auth tests (bug, discovered while working on auth endpoint)"
  - "Refactor duplicated validation logic (chore, discovered while working on auth endpoint)"
```

**Origin context is required for all bugs** — it traces the defect back to the work that introduced it. For features and chores, the origin context is recommended but optional.
<!-- /tracker:none -->

**Validate type matches description** before confirming with user:
- `bug`: fixes broken behavior ("Fix X", "X doesn't work", "X times out")
- `feature`: adds new capability ("Add X", "Implement X")
- `chore`: maintenance, no behavior change ("Clean up X", "Rename X", "Upgrade X")
- `decision`: investigates open question ("Investigate X", "Spike: X")
If the user says "create a chore" but it's fixing a failure, classify as `bug` and confirm.

<!-- metrics:on -->
**Classify the origin** and update session tracker:
- **Discovered**: surfaced by current work. Append to `discovered_beads`. If bug, set `discovered_from`.
- **Added**: user deliberately requests new scope unrelated to current work. Append to `added_beads`. Log to `commitment_changes`.
- **Do not modify `committed_beads` or `carryover_beads`** — frozen at plan confirmation.
<!-- /metrics:on -->

## On Failure

If work fails:
1. Do not close the item
<!-- tracker:beads -->
2. Add context via `bd comments add <id> "Error: [description]"`
<!-- /tracker:beads -->
<!-- tracker:none -->
2. Add context to the item's description in `handoff.yaml`: `"Error: [description]"`
<!-- /tracker:none -->
3. Create follow-up items if needed
4. Seek user guidance before continuing

---

## Commits

When work results in code changes:

### Commit Message Style

Follow Conventional Commits format:

```
feat: add user login button
fix: resolve null pointer in auth handler
docs: update API documentation for auth endpoints
refactor: extract validation logic to shared module
```

### Link to Items

Reference the work item in commits when applicable:

<!-- tracker:beads -->
```bash
git commit -m "feat: add login button

Closes: AES-42"
```
<!-- /tracker:beads -->
<!-- tracker:none -->
```bash
git commit -m "feat: add login button

Closes: login endpoint (handoff entry 2026-04-26)"
```
<!-- /tracker:none -->

### Sync with Git

After completing work:

<!-- tracker:beads -->
```bash
git add <specific-files>
git commit -m "feat: [description]"
bd sync
git push
```
<!-- /tracker:beads -->
<!-- tracker:none -->
```bash
git add <specific-files>
git commit -m "feat: [description]"
git push
```
<!-- /tracker:none -->

> Always stage specific files. Avoid `git add .` — it can accidentally stage secrets, binaries, or temporary files.

> Pushing to a feature branch is ungated and proceeds under autonomy. `git push --force`, pushing to `main`/protected branches, and any `gh pr ...` operation are gated — see [Confirmation Gates](#confirmation-gates-publication-intent).

### Changelog

After completing a set of features, update `changelog.yaml`.

---

## Pull Requests

When the feature branch is ready for merge:

1. **Push the branch** (ungated — proceeds under autonomy):
   ```bash
   git push -u origin <branch-name>
   ```

2. **[GATE] Create PR using the project template:**
   ```bash
   gh pr create --title "<type>: <description>"
   ```
   See [Confirmation Gates](#confirmation-gates-publication-intent). At end-of-request, ask the user before running this command. Read `.github/PULL_REQUEST_TEMPLATE.md` and fill in all sections per `rules/pull-requests.md`. The `gh` CLI auto-populates the body from the template when it exists.

3. **[GATE] Subsequent commits to a branch with an open PR:** Push freely (ungated), but at end-of-request ask the user whether to update the PR title/body to reflect the new work. If approved, do a full template re-review per the [Post-PR updates procedure](#post-pr-updates-full-template-re-review).

4. **[GATE] Request human review:** After creating the PR, always request human review before merging. **NEVER merge PRs to main without explicit human approval.**

5. **[GATE] Merge:** Once approved, squash and merge to keep `main` history clean. Often the user does this via the GitHub UI; if you run `gh pr merge`, ask first.
