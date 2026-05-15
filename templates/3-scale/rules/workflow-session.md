# Workflow: Session Lifecycle

Purpose: How to start a session, reflect on completed work, and hand off cleanly.

> **Terminology for this project:**
> <!-- tracker:beads -->
> "Work item" / "item" / "issue" throughout this file refers to a **bead** — managed via the beads (`bd`) CLI.
> <!-- /tracker:beads -->
> <!-- tracker:none -->
> "Work item" / "item" / "issue" throughout this file refers to a tracked unit of work recorded in `handoff.yaml` `next_steps` (no formal tracker is configured).
> <!-- /tracker:none -->

Use this file at the **beginning and end** of every session. It covers startup
orientation, self-optimization after completing work, and clean handoff. Do not
use this file for implementation details — see `workflow-execution.md` for
branching, commits, and claim/execute checklists.

<!-- tracker:beads -->
> **New to beads?** Start with just two commands: `bd create "task description"` to capture work and `bd close <id>` when it's done. The full workflow below is where you'll end up, but you don't need all of it on day one.
<!-- /tracker:beads -->

---

## Session Startup

On session start, orient yourself with the current work state.

<!-- tracker:beads -->
```bash
bd quickstart            # Onboard to beads (first time)
bd ready --json          # Get unblocked work as structured data
bd list --status open    # See all open issues
bd stale --days 7        # Find neglected issues
```
<!-- /tracker:beads -->
<!-- tracker:none -->
Read `handoff.yaml`:
- `entries[0]` — most recent session's state (in_progress, blockers, next_steps)
- `next_steps` — ordered queue of available work
- Items added more than 7 sessions ago without recent progress are "stale" — surface them for review

There is no automated `ready` query — the first item in `next_steps` without an unfinished prerequisite is the next ready item.
<!-- /tracker:none -->

Review the output to understand:
- What work is ready to be claimed
- What's currently in progress (may need continuation)
- Any blockers or dependencies

<!-- metrics:on -->
### Effort Data

`.claude/metrics.jsonl` is the canonical store for effort actuals vs forecasts. Schema definition: `.claude/schemas/metrics.schema.json`. Each line is a JSON record with bead_id, issue_type, issue_size, phase, forecast/actual tokens, turns, and timestamps. Query for historical averages when estimating new work:

```bash
jq -s 'map(select(.issue_type == "bug" and .issue_size == "small"))
  | {avg_turns: (map(.turns) | add / length),
     avg_output: (map(.actual_output_tokens) | add / length),
     samples: length}' .claude/metrics.jsonl
```
<!-- /metrics:on -->

### First-Time Setup (Optional)

<!-- tracker:beads -->
Install Claude Code hooks for automatic context refresh:

```bash
bd setup claude          # Global installation
bd setup claude --project  # Project-only
bd setup claude --check  # Verify status
```
<!-- /tracker:beads -->
<!-- tracker:none -->
No first-time tracker setup is needed. The kit's session-start hook (in `.claude/hooks/session-start.sh`) handles session initialization automatically.
<!-- /tracker:none -->

---

## Self-Optimization Routine

After completing significant work, analyze if patterns should be captured.

### Analyze

Review the work just completed:
- Did the user correct your approach?
- Did you discover undocumented conventions?
- Did a command need extra flags?

### Capture Follow-ups

If you identify improvements or follow-up work:

<!-- tracker:beads -->
```bash
bd create "Update [file] to document [pattern]" --type enhancement
bd create "Add [convention] to project guidance" --type docs
```
<!-- /tracker:beads -->
<!-- tracker:none -->
Append to `handoff.yaml` `next_steps`:

```yaml
next_steps:
  - "Update [file] to document [pattern] (enhancement)"
  - "Add [convention] to project guidance (docs)"
```
<!-- /tracker:none -->

### Compare

Check against current `.md` context files (AGENTS.md, workflow files, etc.).

### Recommend

If a documentation update is warranted, propose the specific edit:
- **Proposed Change:** Exact text to add/remove/change
- **Reasoning:** How this improves future interactions
- **Risk:** Any new burden this introduces

It is perfectly acceptable to find no patterns worth capturing. Improve slowly and iteratively.

---

## Session Completion

Before ending a work session, complete ALL steps:

1. **File items** for any remaining or discovered work
2. **Run quality gates** (tests, linters, builds) if code changed
<!-- tracker:beads -->
3. **Close completed items** via `bd close <id>`
<!-- /tracker:beads -->
<!-- tracker:none -->
3. **Mark completed items** as completed in this session's `handoff.yaml` entry (move from `in_progress` to `completed`)
<!-- /tracker:none -->
4. **Push the feature branch:**
   ```bash
   git push -u origin <branch-name>
   ```
5. **Create PR if work is complete** (see `workflow-execution.md`: Pull Requests)
   - Include all completed items in the PR description
   - Distinguish planned items from items created during development
6. **If work continues next session:**
   - Leave branch open, push current state
   - Document progress in commit messages
7. **Hand off** - provide context for next session
8. **Write handoff note** — Run `/wrapup` to create a structured handoff at `.claude/handoff.yaml`. The next session's `/gogogo` or `/leroy` will read this to orient quickly.
