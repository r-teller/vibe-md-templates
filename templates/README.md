# Templates

Templates are organized by project complexity. Each tier is a self-contained `.claude/` directory — copy the one that matches your project and you're ready to go.

## Choosing a Tier

> **What are you building?**

### 1-starter — "I'm exploring"

Demo, prototype, script, hackathon, learning exercise. Just you, lives days to weeks. If it breaks you restart.

**5 entries:** `claude.md`, `prd.md`, `infra.md`, `changelog.md`, `commands/`

Plain markdown changelog (Keep-a-Changelog format). No beads, no rules, no agents, no hooks. Just enough structure to keep sessions coherent.

### 2-builder — "I'm shipping something"

Internal tool, MVP, side project with real users. Small team (1-5), lives weeks to months. If it breaks someone notices.

**12 entries:** `claude.md`, `prd.md`, `infra.md`, `security.md`, `tests.md`, `changelog.yaml`, `handoff.yaml`, `starter-permissions.json`, `commands/`, `rules/` (workflow.md, standards.md, pull-requests.md), `agents/` (herald, navigator.md, quartermaster, scribe), `skills/` (herald, quartermaster, scribe)

Adds beads tracking (or `none` for no formal tracker), coding standards to prevent AI drift, security/tests scaffolding, structured handoff between sessions, and four agent systems for planning/architecture/UX work.

### 3-scale — "I'm running something"

Production app, multi-month codebase, multiple contributors. Lives months to years. If it breaks users are affected and money/trust is at stake.

**Adds to builder:** `architecture.md`, `backend.md`, `frontend.md`, `data-model.md`, `hooks/` (session-start.sh, token-tracking.sh), `agents/navigator/` specialist subagents (maintenance, recon, survey), `rules/work-item-templates.md` (~1100-line cynefin/sizing/readiness framework, tracker-agnostic), `rules/development-standards.md` (CORRECT/WRONG patterns scaffold), modular workflow files (`workflow-planning.md`, `workflow-execution.md`, `workflow-session.md`, `workflow-agents.md`).

Adds split context files for large codebases, hooks for session lifecycle, navigator subagents for token-efficient session starts, formal issue templates with cynefin classification (clear/complicated/complex/chaotic/disorder), and modular workflow rules organized by lifecycle phase.

## Decision Tree

1. **Will this code outlive the week?** No → tier 1. Yes → continue.
2. **Will I come back with multiple sessions?** No → tier 1. Yes → tier 2 or higher.
3. **Do I want hooks, navigator subagents, modular workflow rules, cynefin classification?** No → tier 2. Yes → tier 3.

The 1→2→3 axis is **size/seriousness** — how big and long-lived is this project?

## Extensions

Extensions are **opt-in modules** that layer additional capability on top of a chosen tier. They represent a *philosophy fork* (do you want this?), not a complexity step.

### `extensions/metrics`

**Adds to tier 3:** Per-segment effort tracking, phase-aware token measurement, cynefin-tagged metrics collection in `.claude/metrics.jsonl`, orphan detection, multi-bead coordinate-phase tracking. Replaces tier 3's basic `token-tracking.sh` with the 871-line phase-aware version and adds `schemas/metrics.schema.json`.

**Pick this if** you want measurable data on your own development patterns: how long features actually take, which cynefin domains correlate with overruns, where token burn concentrates by phase. Useful on long-term codebases where the data compounds.

**Skip this if** you'd rather not standardize on the cynefin/phase taxonomy or you don't need empirical effort metrics.

When the metrics extension is enabled, `<!-- metrics:on -->...<!-- /metrics:on -->` blocks already present in tier 3 files are preserved (their content stays in your project's claude.md, gogogo.md, leroy.md, wrapup.md, workflow-execution.md, workflow-session.md). Without the extension, those blocks are stripped during bootstrap.

See `extensions/metrics/README.md` for details on data collected, queries, and enable/disable instructions.

## Usage

The supported entrypoint for new projects is `scripts/bootstrap.sh`:

```bash
# Bootstrap a new project (interactive — prompts for tier, tracker)
scripts/bootstrap.sh

# Bootstrap a new project, non-interactive
scripts/bootstrap.sh --tier builder --tracker beads

# Bootstrap with the metrics extension (tier 3 + beads required)
scripts/bootstrap.sh --tier scale --tracker beads --metrics high
```

You can also copy a tier directory directly: `cp -r templates/2-builder/. my-project/.claude/` — but `bootstrap.sh` is preferred because it processes `<!-- tracker:* -->` and `<!-- metrics:* -->` conditional blocks based on your choices.

### Existing projects (work in progress)

For adding the kit to an existing project or migrating between tiers, see `scripts/WIP/README.md`. The conversion (`scripts/WIP/convert.sh`) and update (`scripts/WIP/update.sh`) scripts are functional but experimental — their behavior across edge cases hasn't been fully validated yet.

## Tier File Reference

| Path | 1-starter | 2-builder | 3-scale |
|------|:-------:|:-------:|:-----:|
| `claude.md` | x | x | x |
| `prd.md` | x | x | x |
| `infra.md` | x | x | x |
| `changelog.md` (MD format) | x | | |
| `changelog.yaml` (structured) | | x | x |
| `handoff.yaml` | | x | x |
| `security.md` | | x | x |
| `tests.md` | | x | x |
| `architecture.md` | | | x |
| `backend.md` | | | x |
| `frontend.md` | | | x |
| `data-model.md` | | | x |
| `starter-permissions.json` | | x | x |
| `commands/` | x | x | x |
| `rules/workflow.md` | | x | (index) |
| `rules/workflow-{planning,execution,session,agents}.md` | | | x |
| `rules/standards.md` | | x | x |
| `rules/pull-requests.md` | | x | x |
| `rules/work-item-templates.md` | | | x |
| `rules/development-standards.md` | | | x |
| `agents/{herald,quartermaster,scribe}/` | | x | x |
| `agents/navigator.md` | | x | x |
| `agents/navigator/` (subagent specialists) | | | x |
| `hooks/` | | | x |
| `skills/` | | x | x |

## 0-legacy

The original flat templates from before the tier system. No longer updated. Kept for reference only.
