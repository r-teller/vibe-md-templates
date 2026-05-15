---
description: Start a new Claude Code session - load context, check git status, and prepare for work
tier: starter
version: 1.0.0
created: 2026-03-21
changelog:
  - 1.0.0 (2026-03-21): Initial tiered version
---

## Session Startup Checklist

Please perform the following startup tasks to begin this session:

### 0. Status Line Check (First Time Only)

Check if the context status line is configured by checking if `~/.claude/statusline.sh` exists.

**If the file does NOT exist**, offer to set it up:

"I noticed you don't have the context status line configured yet. This shows you real-time token usage at the bottom of your terminal, helping you stay aware of context limits before autocompact triggers.

Would you like me to set it up now? (This is a one-time setup that works across all projects.)"

- **If yes:** Follow the setup process from `/setup-statusline` (check for jq, create script, update settings.json)
- **If no:** Continue with the session startup

**If the file already exists**, skip this step silently and continue.

---

### 1. Environment Setup
- Check if your dev server is running (customize the port for your project)
- If not running, offer to start it in background (e.g., `npm run dev`, `python manage.py runserver`, etc.)
- Confirm the server starts successfully

> **Note:** Customize the dev server command and port for your specific project stack.

### 2. Git Status Check
- Run `git status` to show current branch and any uncommitted changes
- Run `git log -5 --oneline` to show recent commits
- **If there are uncommitted changes:** Ask the user what to do:
  - Commit them now (with a message)
  - Stash them for later
  - Continue without committing
- If there are remote changes (behind origin), pull them with `git pull`

### 3. Load Project Context
Read and internalize the project context:

**Core Context Files (read but don't summarize verbosely):**
- `.claude/claude.md` - Master context and project overview
- `.claude/prd.md` - Product requirements and user stories
- `.claude/infra.md` - Infrastructure and coding conventions

### 4. Summarize Changelog
- Read `.claude/changelog.md` and summarize the most recent entries (what was completed recently)

### 5. Present Options
After gathering context, ask the user:

"Session ready! Here's what I found:
- **Recent work:** [Summary from changelog]

What would you like to work on?"
