# Bootstrap: New Project Setup

Set up the Claude Code Starter Kit for a new project.

---

## Instructions

You are setting up this Claude Code Starter Kit for a new project. Follow these steps exactly.

### Step 0: Identify Source Document (if provided)

If the user provided a source document (implementation plan, PRD, spec, README, etc.):

1. **Read the document fully** before proceeding.
2. **Extract key signals** to recommend a tier:

| Signal | Starter | Builder | Scale |
|--------|---------|---------|-------|
| Users | Just me | Small team, real users | Multiple teams, customers |
| Lifespan | Days to weeks | Weeks to months | Months to years |
| Architecture | Single file/service | Multiple layers/services | Full stack + integrations |
| Auth/Security | None | Basic auth, secrets | OAuth, RBAC, compliance |
| Testing | None/manual | Some tests | Test strategy, CI/CD |
| Dependencies | Few | Moderate | Many, supply chain matters |
| Failure impact | Restart | Someone notices | Users affected, money/trust |

3. **Recommend a tier** with a one-sentence justification based on what you found in the document.
4. **Ask the user to confirm** before proceeding:

> Based on [document name], I'd recommend **[Builder/Scale/Starter]** because [reason].
>
> - **Starter** — Demo, prototype, solo. 4 files, no process overhead.
> - **Builder** — Real app with users. 8 files, beads + coding standards.
> - **Scale** — Production system, team. 11 files, formal issue templates + supply chain.
>
> Which tier would you like?

If no source document was provided, ask the tier question directly.

---

### Step 1: Enter Plan Mode

Before making any changes, enter plan mode. Present the plan showing:
- Which tier was selected
- Which files will be copied and where
- What the final `.claude/` folder structure will look like
- Whether beads will be initialized (Builder + Scale only)

Wait for user approval before proceeding.

---

### Step 2: Copy Templates

Create the `.claude/` folder if it doesn't exist. Copy files from the selected tier to their correct locations:

**Most files go to `.claude/`:**
- Template files (`.md`, `.json`) → `.claude/`
- `rules/` → `.claude/rules/`
- `commands/` → `.claude/commands/`
- `skills/` → `.claude/skills/`
- `agents/` → `.claude/agents/`

**These go to the project root (NOT inside `.claude/`):**
- `.archive/` → `<project-root>/.archive/` (plan history, gitignored)
- `.github/` → `<project-root>/.github/` (PR template)

**Tier-specific:**
- **Starter:** `templates/1-starter/*` → `.claude/` (no root-level files)
- **Builder:** `templates/2-builder/*` → `.claude/`, plus `.archive/` and `.github/` → project root
- **Scale:** `templates/3-scale/*` → `.claude/`, plus `.archive/` and `.github/` → project root

For Scale tier, also copy `starter-permissions.json` → `.claude/settings.local.json` (or merge into existing).

---

### Step 3: Initialize Beads (Builder + Scale only)

Run `bd quickstart` to set up issue tracking.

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

Skip this step for Starter tier.

---

### Step 4: Populate from Source Document (if provided)

If a source document was provided in Step 0, use it to pre-populate the templates:

#### 4a: Fill Templates

Scan the source document and fill in what you can:

- **`prd.md`** — Extract project name, summary, target users, key features, exclusions. For Builder/Scale, write features as user stories.
- **`infra.md`** — Extract language, framework, architecture, how to run, data storage, external services.
- **`security.md`** (Builder/Scale) — Extract auth method, data sensitivity, secrets approach.
- **`tests.md`** (Builder/Scale) — Extract testing frameworks, test strategy, key scenarios.
- **`architecture.md`** (Scale) — Extract tech stack with versions, system diagram, technology decisions.
- **`backend.md`** / **`frontend.md`** / **`data-model.md`** (Scale) — Extract API routes, UI patterns, and schema if present in source.
- **`rules/standards.md`** (Builder/Scale) — Extract any coding conventions, patterns, or constraints mentioned.

Mark anything you couldn't determine with `[TODO: fill in]` so the user can find and complete them.

#### 4b: Create Beads (Builder + Scale only)

Extract work items from the source document and create beads:

1. **Identify phases/milestones** — Group work into logical phases.
2. **Create an epic** for each phase:
   ```bash
   bd create "Phase 1: [name]" --type epic
   ```
3. **Create child beads** for each feature/task within a phase:
   ```bash
   bd create "[feature title]" --type feature --parent <epic-id>
   ```
4. **For Scale tier:** Use the Stub Template from `rules/work-item-templates.md` — fill Summary, Persona, Phase, Open Questions, and Rough Size. Set triage state based on phase:
   - Phase 1 beads → `triage=triaged` (ready to be fully spec'd)
   - Later phase beads → `triage=backlog` (intentionally incomplete)
5. **Set dependencies** where the source document implies sequencing:
   ```bash
   bd dep add <later-id> <earlier-id> -t blocks
   ```
6. **Present summary** to user:
   > Created X beads across Y phases:
   > - Phase 1: N beads (triaged — ready to spec)
   > - Phase 2: N beads (backlog — will enrich after Phase 1)
   > - Phase 3: N beads (backlog)

---

### Step 5: Offer Status Line Setup

Ask:
> "Would you like to set up the context status line? This shows your token usage in real-time and is **highly recommended**. Easy to remove later if you don't want it."

If yes, guide them through `/setup-statusline`.

---

### Completion

Verify all files are in place, then tell the user:

**For Starter:**
> Your project is set up!
>
> - Run `/gogogo` to start a session
> - Run `/story` to add features to your PRD
> - Edit the files in `.claude/` to add your project details

**For Builder:**
> Your project is set up with beads issue tracking!
>
> - Run `/gogogo` to start a session (or `/leroy` for lightweight startup)
> - Run `bd ready` to see available work
> - Run `/story` to add features
> - Run `/scribe` for document creation and planning
> - Run `/quartermaster` for technical architecture analysis
> - Run `/wrapup` when you're done to capture your handoff

**For Scale:**
> Your project is set up with full process support!
>
> - Run `/gogogo` to start a session (or `/leroy` for lightweight startup)
> - Run `bd ready` to see available work
> - Beads use templates from `rules/work-item-templates.md` — run `bd lint <id>` to check quality
> - Run `/scribe` for document creation and planning
> - Run `/quartermaster` for technical architecture analysis
> - Run `/wrapup` when you're done to capture your handoff
