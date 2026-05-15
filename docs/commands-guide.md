# Commands & Skills Guide

Commands and skills live inside each template tier under `commands/`, `skills/`, and `agents/`. The available set and behavior vary by tier.

---

## Session Management

### `/gogogo` -- Full Session Startup

**Tiers:** All (varies by tier)

Reads project docs, checks for handoff notes from previous sessions, reviews pending work, and orients you for the current session.

- **Starter:** Reads core docs (claude.md, PRD, infra, changelog).
- **Builder/Scale:** Also checks beads backlog, reads handoff.md, runs navigator agent.

```
/gogogo
```

### `/leroy` -- Lightweight Startup

**Tiers:** Builder, Scale

Quick startup via the navigator agent. Delegates heavy context reads to a subagent, keeping the main conversation lean. Saves ~2-4K tokens compared to `/gogogo`.

**When to use which:**
- `/gogogo` — First session on a project, complex cross-cutting work, or when you need all context files in the main conversation.
- `/leroy` — Continuing previous work, focused on a specific bead, or long-running projects where token budget matters.

```
/leroy
```

### `/wrapup` -- Session Wrapup

**Tiers:** All (varies by tier)

Verifies work, writes a handoff note for the next session, and runs a brief retro.

- **Starter:** Verifies changes, writes handoff.md.
- **Builder/Scale:** Also logs issues to beads, captures doc gaps in enhancements.md.

```
/wrapup
```

---

## Planning & Features

### `/story` -- Add Features to PRD

**Tiers:** All (varies by tier)

Interactive feature planning. Walks through defining a feature and adds it to the PRD.

- **Starter:** Adds a simplified feature entry.
- **Builder/Scale:** Full user story format with acceptance criteria.

```
/story
```

---

## Prompt Engineering

### `/create-prompt` -- R.G.C.O.A. Framework Prompt Builder

**Tiers:** All

Builds a structured prompt using the Role, Goal, Context, Output, Audience framework.

```
/create-prompt
```

### `/create-research-prompt` -- Deep Research Prompt Builder

**Tiers:** All

Builds a prompt optimized for deep research tasks with multi-source analysis.

```
/create-research-prompt
```

### `/improve-prompt` -- Fix Existing Prompts

**Tiers:** All

Takes an existing prompt and improves it -- fixes ambiguity, adds structure, sharpens instructions.

```
/improve-prompt
```

---

## Utility

### `/setup-statusline` -- Token Usage Status Bar

**Tiers:** All

One-time setup. Configures a status bar showing token usage in your terminal.

```
/setup-statusline
```

---

## Skills (Builder + Scale Only)

Skills are interactive dispatchers that route to specialist agents. Each skill has a top-level dispatcher and multiple specialist workers.

### `/scribe` -- Document Creation & Planning

Dispatcher for document and planning workflows.

**Specialists:**
- **scribe-init** -- Project setup and doc scaffolding
- **scribe-prd** -- Requirements gathering and PRD updates
- **scribe-brief** -- Executive summaries and status reports
- **scribe-plan** -- Planning sessions and milestone definition

```
/scribe
> What would you like to work on?
> "Update the PRD with the new auth flow"
```

### `/quartermaster` -- Technical Architecture & Backlog

Dispatcher for architecture review and backlog management.

**Specialists:**
- **quartermaster-backlog-review** -- Backlog grooming and prioritization
- **quartermaster-feature-fit** -- Evaluate whether a feature fits the current architecture
- **quartermaster-tech-review** -- Technical design review
- **quartermaster-coordination** -- Cross-cutting concern tracking

```
/quartermaster
> What needs review?
> "Review the database migration plan"
```

### `/herald` -- UI/UX Design & Accessibility

Dispatcher for design review and accessibility auditing.

**Specialists:**
- **herald-review** -- UI/UX design review
- **herald-system** -- Design system consistency
- **herald-prototype** -- Prototype and wireframe generation
- **herald-a11y** -- Accessibility audit and WCAG compliance

```
/herald
> What should I look at?
> "Audit the settings page for accessibility"
```

---

## Skill Coordination Flow

Skills follow a read-then-write coordination pattern:

1. **Quartermaster/Herald** analyze the codebase and beads backlog, then recommend changes (read-only on beads).
2. **User** reviews and approves the recommendations.
3. **Scribe** executes the approved changes -- updates PRD, creates/modifies beads, updates docs.

This prevents conflicting writes and keeps the user in control.

---

## Tier Availability Summary

| Command/Skill | Starter | Builder | Scale |
|---------------|---------|---------|-------|
| `/gogogo` | Simplified | Full | Full + effort tracking |
| `/leroy` | -- | Yes | Yes |
| `/wrapup` | Simplified | Full | Full + bead linting |
| `/story` | Simplified | Full | Full |
| `/create-prompt` | Yes | Yes | Yes |
| `/create-research-prompt` | Yes | Yes | Yes |
| `/improve-prompt` | Yes | Yes | Yes |
| `/setup-statusline` | Yes | Yes | Yes |
| `/scribe` | -- | Yes | Yes |
| `/quartermaster` | -- | Yes | Yes |
| `/herald` | -- | Yes | Yes |

---

For template structure details, see [template-guide.md](template-guide.md).

For setup instructions, see [quick-start.md](quick-start.md).
