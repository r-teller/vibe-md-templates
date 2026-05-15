# Workflow: Agents and Testing

Purpose: Multi-agent coordination, Playwright testing conventions, and agent-assisted workflows.

> **Terminology for this project:**
> <!-- tracker:beads -->
> "Work item" / "item" / "issue" throughout this file refers to a **bead** — managed via the beads (`bd`) CLI.
> <!-- /tracker:beads -->
> <!-- tracker:none -->
> "Work item" / "item" / "issue" throughout this file refers to a tracked unit of work recorded in `handoff.yaml` `next_steps` (no formal tracker is configured).
> <!-- /tracker:none -->

Use this file when **coordinating multiple agents** on the same project, running
**Playwright tests** for UI verification, or deciding when to suggest agent-
assisted workflows (`/scribe`, `/quartermaster`). This file is not needed for
single-agent sessions doing standard implementation work.

---

## Multi-Agent Coordination (Optional)

<!-- tracker:beads -->
When running multiple agents on the same project, use these flags to prevent conflicts and maintain audit trails.

### Actor Tracking

Tag updates with an actor identifier for audit trails:

```bash
bd update AES-42 --status in_progress --actor "claude-session-1"
bd close AES-42 --actor "claude-session-1"
```

This logs who/what made each change, useful for debugging and history.

### Assignee Management

Claim work to prevent other agents from picking it up:

```bash
# Claim work for this agent
bd update AES-42 --status in_progress --assignee "agent-1"

# See what's assigned to a specific agent
bd list --assignee "agent-1"

# Find unclaimed ready work
bd ready --assignee ""
```

### Multi-Agent Workflow

1. On startup, check for unclaimed work: `bd ready --assignee ""`
2. Claim with both status and assignee: `bd update <id> --status in_progress --assignee "<agent-id>"`
3. Tag all updates with `--actor` for traceability
4. On completion, close with actor: `bd close <id> --actor "<agent-id>"`
<!-- /tracker:beads -->
<!-- tracker:none -->
Multi-agent coordination is **not recommended** for `tracker:none` projects — the no-tracker setup lacks atomic claim semantics, so two parallel sessions can step on the same work without detection. If you need to run multiple agents concurrently, switch to a formal tracker (beads) at conversion time (`scripts/WIP/convert.sh --tier scale --tracker beads` — note: convert.sh is currently work-in-progress; see `scripts/WIP/README.md`).

For solo-agent sessions, simply read `handoff.yaml` `entries[0]` to see what's in_progress and avoid duplicating it.
<!-- /tracker:none -->

---

## Playwright Testing

When testing features with Playwright, follow these conventions for traceability:

### Screenshot Naming Convention

Include the work item ID (or short slug) in screenshot filenames to track screenshots back to specific work:

```
<item-id-or-slug>-<description>.png
```

Examples:
- `AES-42-menu-screen.png`
- `AES-43-ship-controls.png`
- `auth-flow-login-success.png` (when no formal ID exists, use a stable slug)

### Testing Workflow

1. **Before testing:** Ensure the dev server is running
2. **Install browser if needed:** Use `browser_install` tool
3. **Navigate to app:** Use `browser_navigate` to load the application
4. **Take baseline screenshot:** Capture initial state with work item ID (or slug) prefix
5. **Test interactions:** Use keyboard/mouse tools to test functionality
6. **Capture results:** Screenshot each significant state change
7. **Close browser:** Clean up with `browser_close` when done

### Screenshot Storage

Screenshots are saved to `.playwright-mcp/` directory. Consider:
- Adding `.playwright-mcp/` to `.gitignore` for temporary test screenshots
- Moving important screenshots to a `docs/` or `tests/screenshots/` folder if they should be preserved

---

## Agent-Assisted Workflows

When working on complex tasks, suggest and use these agent systems to improve planning and execution quality.
<!-- tracker:beads -->
All agent workflows track work through beads.
<!-- /tracker:beads -->
<!-- tracker:none -->
Agents append created work items to `handoff.yaml` `next_steps` and read existing items from there.
<!-- /tracker:none -->

### When to Suggest Scribe (`/scribe`)

Suggest `/scribe` when the user needs to:
<!-- tracker:beads -->
- **Set up a new project** → `/scribe setup` (populates templates, initializes beads)
- **Draft requirements** → `/scribe draft PRD for [feature]` (creates PRD + backlog items)
- **Create executive summaries** → `/scribe brief about [topic]` (two-page decision memos)
- **Run a planning session** → `/scribe plan [topic]` (facilitates goals, constraints, next steps — all tracked as beads issues)
<!-- /tracker:beads -->
<!-- tracker:none -->
- **Set up a new project** → `/scribe setup` (populates templates, populates initial `handoff.yaml` `next_steps`)
- **Draft requirements** → `/scribe draft PRD for [feature]` (creates PRD; appends per-feature stub entries to `handoff.yaml` `next_steps`)
- **Create executive summaries** → `/scribe brief about [topic]` (two-page decision memos)
- **Run a planning session** → `/scribe plan [topic]` (facilitates goals, constraints, next steps — all appended to `handoff.yaml` `next_steps`)
<!-- /tracker:none -->

### When to Suggest Quartermaster (`/quartermaster`)

Suggest `/quartermaster` when the user needs to:
<!-- tracker:beads -->
- **Prioritize work** → `/quartermaster review backlog` (analyzes beads, recommends next items)
- **Integrate a new feature** → `/quartermaster add [feature]` (architectural fit analysis)
- **Assess code health** → `/quartermaster review tech` (gaps, tech debt, security concerns)
- **Approve and execute plans** → `/quartermaster coordinate` (structured handoff to Scribe for beads creation)
<!-- /tracker:beads -->
<!-- tracker:none -->
- **Prioritize work** → `/quartermaster review backlog` (analyzes `handoff.yaml` `next_steps`, recommends ordering)
- **Integrate a new feature** → `/quartermaster add [feature]` (architectural fit analysis)
- **Assess code health** → `/quartermaster review tech` (gaps, tech debt, security concerns)
- **Approve and execute plans** → `/quartermaster coordinate` (structured handoff to Scribe for `handoff.yaml` updates)
<!-- /tracker:none -->

### Agent Coordination Flow

1. Quartermaster analyzes and recommends (read-only)
2. When a plan is approved, Quartermaster coordinates with Scribe
<!-- tracker:beads -->
3. Scribe executes all beads operations (`bd create`, `bd update`, `bd close`, `bd dep add`)
4. All work items are tracked as beads issues — no planning artifacts exist outside beads
<!-- /tracker:beads -->
<!-- tracker:none -->
3. Scribe appends new entries to `handoff.yaml` `next_steps` and updates statuses in-place
4. All work items are tracked in `handoff.yaml` — no planning artifacts exist outside it
<!-- /tracker:none -->

### Recognition Triggers

Proactively suggest agents when you detect:
- New data models or schema changes → `/quartermaster`
- Cross-cutting concerns (auth, logging, caching) → `/quartermaster`
- External API integrations → `/quartermaster`
- Performance-sensitive operations → `/quartermaster`
- New feature requests needing structured PRD → `/scribe`
- Need for stakeholder communication → `/scribe brief`
- Session planning with multiple work items → `/scribe plan`
