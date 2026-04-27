# Convert: Add Starter Kit to Existing Project

Add the Claude Code Starter Kit to a project that already has some Claude Code configuration.

---

## Instructions

You are adding the Claude Code Starter Kit to an existing project. Your job is to assess the project, recommend the right tier, and carefully merge templates without disrupting the user's existing setup.

### Step 0: Assess the Project

Scan the project to understand what exists and recommend a tier.

#### 0a: Scan Existing Setup

Check what's already in place:
- `.claude/` folder contents (templates, commands, rules, settings)
- `.claude/settings.local.json` (existing permissions)
- `.beads/` folder (issue tracking)
- `agents/` directory
- Project root for signals: `package.json`, `requirements.txt`, `go.mod`, `Cargo.toml`, `Dockerfile`, `.github/workflows/`, test directories

#### 0b: Infer Tier from Project Signals

| Signal | Starter | Builder | Scale |
|--------|---------|---------|-------|
| Users | Just me | Small team, real users | Multiple teams, customers |
| Lifespan | Days to weeks | Weeks to months | Months to years |
| Architecture | Single file/service | Multiple layers/services | Full stack + integrations |
| Auth/Security | None | Basic auth, secrets | OAuth, RBAC, compliance |
| Testing | None/manual | Some tests | Test strategy, CI/CD |
| Dependencies | Few | Moderate | Many, supply chain matters |
| Failure impact | Restart | Someone notices | Users affected, money/trust |

Also infer from what already exists in `.claude/`:
- Has only claude.md + prd.md → likely Starter-level
- Has security.md, workflow.md, standards → at least Builder
- Has sbom.md, work-item-templates, multi-agent config → Scale

#### 0c: Recommend and Confirm

> Based on what I found in your project, I'd recommend **[tier]** because [reason].
>
> What you have now: [summary of existing .claude/ files]
>
> - **Starter** — 4 files, no process overhead. Good for demos and prototypes.
> - **Builder** — 8 files, beads + coding standards. Good for real apps with users.
> - **Scale** — 11 files, formal issue templates + supply chain. Good for production systems.
>
> Which tier would you like?

Wait for user confirmation before proceeding.

---

### Step 1: Enter Plan Mode

Before making any changes, enter plan mode. Present the plan showing:
- Tier selected
- Categorization of every file (see below)
- How permissions will be merged
- What the final `.claude/` structure will look like

Wait for user approval before proceeding.

---

### Step 2: Categorize Files

Compare the selected tier's templates against what exists. For every file, assign a category:

| Category | Meaning | Action |
|----------|---------|--------|
| **ADD** | File doesn't exist yet | Copy from tier |
| **DIFFER** | File exists but content differs | Ask user |
| **MATCH** | File exists and is identical | Skip |
| **EXTRA** | File exists but isn't in the tier | Preserve |

For `rules/` directory: if the project has a flat `workflow.md` in `.claude/` but the tier expects `rules/workflow.md`, flag this as a migration:
> "Your `workflow.md` is in `.claude/` but the [tier] tier expects it in `.claude/rules/` (auto-loaded by Claude Code). Want me to move it?"

---

### Step 3: Handle Existing Files

For each **DIFFER** file, ask the user:
> "`.claude/[filename]` exists and differs from the [tier] template."
> 1. **Keep existing** — preserve your version
> 2. **Replace with template** — use the starter kit version
> 3. **Show me the diff** — I'll show what's different so you can decide

Wait for their decision on each file. Never silently overwrite.

---

### Step 4: Merge Permissions

If `.claude/settings.local.json` exists:
1. Keep ALL existing user permissions
2. Add new permissions from the tier's starter-permissions (Scale) or from common defaults
3. Show what will be added and get approval

If it doesn't exist and the tier is Scale, copy `starter-permissions.json` → `.claude/settings.local.json`.

---

### Step 5: Copy New Files

Copy all **ADD** files from the selected tier to their correct locations:

**To `.claude/`:**
- Template files (`.md`, `.json`) → `.claude/`
- `rules/` → `.claude/rules/`
- `commands/` → `.claude/commands/`
- `skills/` → `.claude/skills/`
- `agents/` → `.claude/agents/`

**To project root (NOT inside `.claude/`):**
- `.archive/` → `<project-root>/.archive/` (Builder + Scale — plan history, gitignored)
- `.github/` → `<project-root>/.github/` (Builder + Scale — PR template, merge with existing if present)

---

### Step 6: Initialize Beads (Builder + Scale only)

If `.beads/` doesn't exist, offer to run `bd quickstart`.

If beads is not installed, tell the user:

> Beads requires [Dolt](https://docs.dolthub.com/introduction/installation) and Node.js. Install with:
> ```bash
> # macOS
> brew install dolt
> # Linux
> sudo bash -c 'curl -L https://github.com/dolthub/dolt/releases/latest/download/install.sh | bash'
> # Then install beads
> npm install -g beads-ts
> ```
>
> If you don't want a formal tracker, choose `none` at the prompt. The templates and commands still work — `bd` commands are skipped, work is tracked via `handoff.yaml` `next_steps` and commit messages.

Skip for Starter tier.

---

### Step 7: Fill Placeholder Content

For newly added template files, scan the project to pre-populate what you can:
- Read `package.json`, `requirements.txt`, `go.mod` etc. for infra.md
- Read existing README, docs, or PRD for prd.md
- Read existing test config for tests.md
- Read existing `.env.example` or auth config for security.md

Mark anything you couldn't determine with `[TODO: fill in]`.

---

### Step 8: Offer Status Line Setup

Ask:
> "Would you like to set up the context status line? This shows your token usage in real-time and is **highly recommended**. Easy to remove later if you don't want it."

If yes, guide them through `/setup-statusline`.

---

### Completion

Provide a clear summary:

> **Conversion complete ([tier] tier):**
>
> | Action | Files |
> |--------|-------|
> | Added | [list] |
> | Updated | [list] |
> | Preserved | [list] |
> | Migrated | [list, e.g., workflow.md → rules/workflow.md] |

Then show next steps appropriate to the tier (same as bootstrap completion message).

---

## Key Principles

1. **Never silently overwrite** — always show what will change
2. **Preserve user customizations** — their existing config takes priority
3. **Merge, don't replace** — especially for permissions
4. **Be transparent** — show diffs when asked
5. **Minimize disruption** — only change what's necessary
6. **Infer, don't interrogate** — use project signals to recommend, don't make the user answer 20 questions
