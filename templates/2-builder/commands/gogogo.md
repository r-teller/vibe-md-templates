---
description: Full session startup — loads context, checks handoff, shows available work
tier: builder
version: 1.1.0
created: 2026-03-21
changelog:
  - 1.1.0 (2026-03-21): Add tracker-conditional blocks
  - 1.0.0 (2026-03-21): Initial tiered version
---

# /gogogo — Full Session Startup

Complete session initialization with full context loading and work item tracking.

## Steps

### 0. Status Line Check
- Check if `~/.claude/statusline.sh` exists
- If missing, offer to set it up for session status tracking

### 1. Environment Setup
- Check if dev server is running (look for common ports: 3000, 5173, 8080)
- If not running, offer to start it based on project config (package.json scripts, etc.)

### 2. Git Status
- Run `git status` to check working tree
- Run `git log -5 --oneline` to see recent commits
- If uncommitted changes exist, ask whether to stash, commit, or continue
- If behind remote, run `git pull --rebase`

### 3. Load Project Context
Read these files and hold key details in context:
- `.claude/claude.md` — project identity and conventions
- `.claude/prd.md` — product requirements and stories
- `.claude/infra.md` — infrastructure and deployment setup
- `.claude/security.md` — security constraints and practices
- `.claude/tests.md` — testing strategy and patterns

> Note: Files in `rules/` are auto-loaded by Claude and do not need manual reads.

If any file is missing, note it but continue.

### 4. Check Handoff
- Read `.claude/handoff.yaml` if it exists
- Summarize the last session's state: what changed, what's left, any gotchas
- If no handoff exists, note this is a fresh start

### 5. Summarize Changelog
- Read `.claude/changelog.yaml` and summarize the 5 most recent entries
- Note any patterns (e.g., lots of bug fixes, new feature streak)

<!-- tracker:beads -->
### 6. Beads Status
- Run `bd list` to see all tracked issues
- Run `bd ready` to see available work items
- Note any issues with status `in_progress` — these may be continuations
<!-- /tracker:beads -->
<!-- tracker:github -->
### 6. Work Item Status
- Run `gh issue list --state open --label "in-progress"` to see current work
- Run `gh issue list --state open --label "ready"` to see available work
- Note any in-progress issues — these may be continuations
<!-- /tracker:github -->
<!-- tracker:none -->
### 6. Work Status
- Review handoff.yaml for in-progress and next-step items from the last session
- Check for any TODO comments or notes in the codebase
<!-- /tracker:none -->

### 7. Environment Check
- Verify `.env` files exist (`.env`, `.env.local`, `.env.development`, etc.)
- Do NOT read or display contents — just confirm presence
- If missing, warn that environment setup may be needed

### 8. Present Options

Output a structured summary:

<!-- tracker:beads -->
```
Session ready! Here's what I found:
- **Last session:** [Summary from handoff.yaml]
- **Recent work:** [Summary from changelog]
- **In progress:** [Any in-progress beads from bd list]
- **Ready to start:** [Available beads from bd ready]

What would you like to work on?
1. Continue: [in-progress bead if any]
2. Next up: [top bead from bd ready]
3. Something else - describe what you'd like to do
```
<!-- /tracker:beads -->
<!-- tracker:github -->
```
Session ready! Here's what I found:
- **Last session:** [Summary from handoff.yaml]
- **Recent work:** [Summary from changelog]
- **In progress:** [Any in-progress issues]
- **Ready to start:** [Available issues labeled ready]

What would you like to work on?
1. Continue: [in-progress issue if any]
2. Next up: [top ready issue]
3. Something else - describe what you'd like to do
```
<!-- /tracker:github -->
<!-- tracker:none -->
```
Session ready! Here's what I found:
- **Last session:** [Summary from handoff.yaml]
- **Recent work:** [Summary from changelog]
- **Next steps:** [Items from handoff next_steps]

What would you like to work on?
1. Continue: [in-progress item from handoff]
2. Next up: [top next_step]
3. Something else - describe what you'd like to do
```
<!-- /tracker:none -->

Wait for the user to choose before proceeding.
