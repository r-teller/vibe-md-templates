# Template Guide

Reference for the tier-based template structure. For tier selection guidance, see `templates/README.md`.

---

## Understanding File Format

Command, skill, and rule files start with a metadata block between `---` markers (called "frontmatter"). This is configuration for the kit — you don't need to edit it:

```yaml
---
description: What this command does
tier: builder
version: 1.0.0
---
```

Everything below the second `---` is the actual instructions Claude follows.

---

## Template Hierarchy by Tier

### Starter

```
claude.md              <- Master context
├── prd.md             <- What you're building (simplified)
├── infra.md           <- How it's built
└── changelog.md       <- Version history
```

Minimal setup. No external dependencies. Good for trying the system or solo projects.

### Builder

```
claude.md              <- Master context
├── prd.md             <- What you're building (full user stories)
├── infra.md           <- How it's built
├── security.md        <- Auth, secrets, data sensitivity
├── tests.md           <- Testing strategy
├── changelog.yaml     <- Structured version history
├── handoff.yaml       <- Session handoff log
└── rules/                (auto-loaded by Claude Code)
    ├── workflow.md    <- Dev workflow with beads
    ├── standards.md   <- Coding constraints
    └── pull-requests.md <- PR template usage rule
```

Full documentation suite with beads integration. Supports skills and agents.

### Scale

```
claude.md              <- Master context
├── architecture.md    <- System overview, tech stack, product guidance, how to run
├── backend.md         <- API routes, service patterns (on-demand)
├── frontend.md        <- Pages, components, conventions (on-demand)
├── data-model.md      <- Schema, ERD, migrations (on-demand)
├── security.md        <- Auth, secrets, data sensitivity
├── tests.md           <- Testing strategy
├── changelog.yaml     <- Structured version history
├── handoff.yaml       <- Session handoff log
├── starter-permissions.json  <- Pre-approved permissions
└── rules/                (auto-loaded by Claude Code)
    ├── workflow.md    <- Full workflow + multi-agent coordination
    ├── standards.md   <- Coding constraints
    ├── pull-requests.md <- PR template usage rule
    └── work-item-templates.md  <- Work item templates, cynefin classification, sizing, readiness gates
```

Scale replaces Builder's collapsed files (prd.md, infra.md) with an expanded architecture. Product vision lives in `architecture.md` Product Guidance section. Feature specs live in beads. Technology decisions (formerly sbom.md) are a table in `architecture.md`.

---

## Rules Directory

Files in `.claude/rules/` are auto-loaded by Claude Code into every conversation. This is where constraints belong -- workflow rules, coding standards, issue templates. They do not need to be read manually; Claude Code picks them up automatically.

---

## Key Differences Between Tiers

| Aspect | Starter | Builder | Scale |
|--------|---------|---------|-------|
| **Master context** | References 3 files | References 4 files + rules | References architecture + on-demand files + rules |
| **Product spec** | `prd.md` (simplified) | `prd.md` (full user stories) | `architecture.md` Product Guidance + beads |
| **Infrastructure** | `infra.md` (collapsed) | `infra.md` (collapsed) | `architecture.md` + `backend.md`, `frontend.md`, `data-model.md` |
| **Changelog** | `changelog.md` (plain) | `changelog.yaml` (structured) | `changelog.yaml` (structured) |
| **Workflow** | None | Base workflow with beads | Full workflow + multi-agent + Playwright |
| **Work item templates** | None | None | `work-item-templates.md` with cynefin + sizing + readiness gates |

---

## Conflict Resolution

Priority order (highest wins):

| Priority | Builder | Scale |
|----------|---------|-------|
| 1 | Security (`security.md`) | Safety (`security.md`) |
| 2 | Infrastructure (`infra.md`) | Architecture (`architecture.md`) |
| 3 | Standards (`rules/standards.md`) | Standards (`rules/standards.md`) |
| 4 | Conventions (`claude.md`) | Conventions (`claude.md`) |
| 5 | Features (`prd.md`) | Features (beads, `architecture.md` Product Guidance) |
| 6 | Workflow (`rules/workflow.md`) | Workflow (`rules/workflow.md`) |

---

## Session Artifacts

These files ship as empty skeletons with the template and get populated during sessions:

- **`handoff.yaml`** -- Ships with an empty `entries: []` and a `template_entry` schema. `/wrapup` prepends a new entry each session. `/gogogo` and `/leroy` read `entries[0]` to orient. Builder+Scale only.
- **`changelog.yaml`** -- Ships with an empty `entries: []` and a `template_entry` schema. `/wrapup` prepends a new entry with version, summary, and changes by area. Builder+Scale only.

These files are created at runtime (not part of the initial template):

- **`enhancements.md`** -- Doc gaps captured during sessions. Created by `/wrapup` step 5 when gaps are found. Reviewed periodically. Builder+Scale only.

---

## Additional Structure (Builder + Scale)

Beyond the core docs, Builder and Scale tiers include:

```
commands/          <- Slash commands (/gogogo, /wrapup, /story, etc.)
skills/            <- Interactive dispatchers (scribe, quartermaster, herald)
agents/            <- Specialist workers (navigator, scribe-*, quartermaster-*, herald-*)
.github/
  PULL_REQUEST_TEMPLATE.md  <- PR template with beads integration
```

- **commands/** -- Each slash command is a markdown file that Claude Code loads when invoked.
- **skills/** -- Dispatchers that route user requests to the right specialist agent.
- **agents/** -- Specialist workers that perform focused tasks (e.g., scribe-prd writes requirements, herald-a11y audits accessibility).
- **PR template** -- Standardized pull request format with bead references and checklist.

---

For setup instructions, see [quick-start.md](quick-start.md).

For command and skill reference, see [commands-guide.md](commands-guide.md).
