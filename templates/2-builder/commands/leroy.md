---
description: Lightweight session startup — delegates heavy reads to navigator subagent for token efficiency
tier: builder
version: 1.1.0
created: 2026-03-21
changelog:
  - 1.1.0 (2026-03-21): Add tracker-conditional blocks
  - 1.0.0 (2026-03-21): Initial tiered version
allowed-tools: Task
---

# /leroy — Lightweight Session Startup

> Use `/leroy` for focused work and shorter sessions. Use `/gogogo` when you need full context loaded.

Token-efficient startup that delegates heavy context reads to a navigator subagent, keeping the main conversation lean.

## Steps

### 0. Status Line Check
- Check if `~/.claude/statusline.sh` exists
- If missing, offer to set it up

### 1. Quick Environment
- Run `git status` to check working tree state
- Run `git log -5 --oneline` to see recent history
- **Do NOT read full context files** (prd.md, infra.md, etc.) in the main context

### 2. Navigator Orientation

Dispatch a navigator subagent via Task to read all heavy context and return a compressed summary.

**Task prompt for navigator:**

<!-- tracker:beads -->
> Read the following files and compile a Navigator Report:
> - `.claude/handoff.yaml` (if exists)
> - `.claude/changelog.yaml` (recent entries)
> - `.claude/prd.md` (active stories only)
> - Run `bd list` for all issues
> - Run `bd ready` for available work
> - Run `git log -10 --oneline` for recent commits
>
> Return ONLY this structured report:
>
> ### Navigator Report
> - **Last Handoff:** [summary from handoff.yaml if exists, or "No handoff found"]
> - **Recent Work:** [last 3 closed beads + last 3 commits]
> - **In Progress:** [any in_progress beads]
> - **Ready to Start:** [top 3 from bd ready with size estimates]
> - **Context to Load:** [2-3 most relevant files for likely next work]
> - **Recommended Work:** [what to do next, with reasoning]
<!-- /tracker:beads -->
<!-- tracker:github -->
> Read the following files and compile a Navigator Report:
> - `.claude/handoff.yaml` (if exists)
> - `.claude/changelog.yaml` (recent entries)
> - `.claude/prd.md` (active stories only)
> - Run `gh issue list --state open --label "in-progress"` for current work
> - Run `gh issue list --state open --label "ready"` for available work
> - Run `git log -10 --oneline` for recent commits
>
> Return ONLY this structured report:
>
> ### Navigator Report
> - **Last Handoff:** [summary from handoff.yaml if exists, or "No handoff found"]
> - **Recent Work:** [last 3 closed issues + last 3 commits]
> - **In Progress:** [any in-progress issues]
> - **Ready to Start:** [top 3 ready issues with size estimates]
> - **Context to Load:** [2-3 most relevant files for likely next work]
> - **Recommended Work:** [what to do next, with reasoning]
<!-- /tracker:github -->
<!-- tracker:none -->
> Read the following files and compile a Navigator Report:
> - `.claude/handoff.yaml` (if exists)
> - `.claude/changelog.yaml` (recent entries)
> - `.claude/prd.md` (active stories only)
> - Run `git log -10 --oneline` for recent commits
>
> Return ONLY this structured report:
>
> ### Navigator Report
> - **Last Handoff:** [summary from handoff.yaml if exists, or "No handoff found"]
> - **Recent Work:** [last 3 commits + recent changelog entries]
> - **In Progress:** [items from handoff next_steps]
> - **Context to Load:** [2-3 most relevant files for likely next work]
> - **Recommended Work:** [what to do next, with reasoning]
<!-- /tracker:none -->

### 3. Present Report

Display the Navigator Report and present options:

<!-- tracker:beads -->
```
Session ready! Here's what the navigator found:

[Navigator Report]

What would you like to work on?
1. Continue: [in-progress bead if any]
2. Next up: [top bead from bd ready]
3. Something else - describe what you'd like to do
```
<!-- /tracker:beads -->
<!-- tracker:github -->
```
Session ready! Here's what the navigator found:

[Navigator Report]

What would you like to work on?
1. Continue: [in-progress issue if any]
2. Next up: [top ready issue]
3. Something else - describe what you'd like to do
```
<!-- /tracker:github -->
<!-- tracker:none -->
```
Session ready! Here's what the navigator found:

[Navigator Report]

What would you like to work on?
1. Continue: [in-progress item from handoff]
2. Next up: [top next_step]
3. Something else - describe what you'd like to do
```
<!-- /tracker:none -->

Wait for the user to choose.

### 4. Claim and Track

Once the user picks a task:
<!-- tracker:beads -->
- Run `bd update <id> --status in_progress` to claim the bead
<!-- /tracker:beads -->
<!-- tracker:github -->
- Run `gh issue edit <number> --add-label "in-progress" --remove-label "ready"` to claim the issue
<!-- /tracker:github -->
<!-- tracker:none -->
- Note the selected work in the session context
<!-- /tracker:none -->
- Only then load relevant context files for the chosen work (keep it targeted)
