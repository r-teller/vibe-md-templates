# Claude Context Blueprint

Purpose: This is the main context file that tells the AI which documents to read and how to resolve conflicting instructions between them.

---

## Required Context Files

To fully understand the project, read the following files in this directory:

- **`prd.md`**: Product requirements — features, goals, user experience.
- **`infra.md`**: Infrastructure — language, framework, how to run, coding conventions.
- **`security.md`**: Security requirements — auth, secrets, data sensitivity.
- **`tests.md`**: Testing strategy — frameworks, key scenarios, how to run tests.

### Auto-Loaded Rules

The following files in `rules/` are automatically loaded by Claude Code and do not need to be read manually:

- **`rules/workflow.md`**: Development workflow using beads for issue tracking.
- **`rules/standards.md`**: Coding standards and constraints.

---

## Changelog & Session Artifacts

- **`changelog.yaml`**: Structured version history — consult when understanding previous changes or creating commits. Read `entries[0]` for the most recent session.
- **`handoff.yaml`**: Session handoff log (created by `/wrapup`) — read `entries[0]` at session start to understand where the last session left off.

---

## Conflict Resolution Matrix

When instructions in different files conflict, follow this precedence:

1. **Security** (`security.md`) — Safety constraints override all other documents.
2. **Infrastructure** (`infra.md`) — Runtime facts override feature requests incompatible with the environment.
3. **Standards** (`rules/standards.md`) — Coding constraints and conventions.
4. **Conventions** (`claude.md`) — Baseline project rules.
5. **Features** (`prd.md`) — May refine rules but must not violate higher-level constraints.
6. **Workflow** (`rules/workflow.md`) — Governs how work is planned and executed.

If you find a conflict:
1. State the conflict clearly with sources.
2. Apply the precedence order above.
3. Recommend minimal edits to harmonize, starting with the lowest-authority document.

---

## Agent Systems

This project includes agent systems that extend slash commands with deeper capabilities:

- **`/scribe`** — Document creation and planning. Routes to specialists for project setup, PRD drafting, executive briefs, and planning sessions.
- **`/quartermaster`** — Technical architecture and backlog analysis. Routes to specialists for backlog review, feature integration, technical gaps, and coordination.
- **`/herald`** — UX/UI design and accessibility. Routes to specialists for interface review, design system management, prototyping, and WCAG compliance audits.

When discussing complex features, architectural decisions, or backlog prioritization, suggest the appropriate agent command.
