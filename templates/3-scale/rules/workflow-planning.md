# Workflow: Planning

Purpose: How to scope, structure, and track work items.

> **Terminology for this project:**
> <!-- tracker:beads -->
> "Work item" / "item" / "issue" throughout this file refers to a **bead** — managed via the beads (`bd`) CLI.
> <!-- /tracker:beads -->
> <!-- tracker:none -->
> "Work item" / "item" / "issue" throughout this file refers to a tracked unit of work recorded in `handoff.yaml` `next_steps` (no formal tracker is configured).
> <!-- /tracker:none -->

Use this file when **scoping new work** — breaking features into items, setting
priorities, linking dependencies, and capturing user-requested work mid-session.
Do not use this file for implementation steps — see `workflow-execution.md` for
branching, coding, and commits.

---

## Break Work into Issues

Create **fine-grained** issues for each discrete piece of work. Smaller issues = better agent decisions and cheaper sessions.

<!-- tracker:beads -->
```bash
bd create "Implement auth endpoint" --type feature
bd create "Add auth tests" --type task
bd create "Update API docs for auth" --type chore
bd create "Fix login crash" --type bug -p 0
```
<!-- /tracker:beads -->
<!-- tracker:none -->
Append entries to `handoff.yaml` `next_steps` — one per discrete piece of work. Include a one-line title, the type, and (where helpful) a priority hint:

```yaml
next_steps:
  - "Implement auth endpoint (feature)"
  - "Add auth tests (task)"
  - "Update API docs for auth (chore)"
  - "Fix login crash (bug, P0)"
```
<!-- /tracker:none -->

## Issue Types

| Type | Use For |
|------|---------|
| `bug` | Defects, errors, crashes |
| `feature` | New functionality |
| `task` | General work items |
| `epic` | Large initiatives (parent of multiple issues) |
| `chore` | Maintenance, docs, cleanup |

## Priority Levels

Set priority with `-p` flag (0 = most urgent):

| Priority | Meaning | Example |
|----------|---------|---------|
| `-p 0` | Critical | Production down, security issue |
| `-p 1` | High | Blocking other work |
| `-p 2` | Medium | Normal feature work (default) |
| `-p 3` | Low | Nice to have |
| `-p 4` | Backlog | Future consideration |

<!-- tracker:beads -->
```bash
bd create "Security vulnerability" --type bug -p 0
bd update AES-42 --priority 1  # Escalate priority
bd list --priority-min 0 --priority-max 1  # Show P0-P1 only
```
<!-- /tracker:beads -->
<!-- tracker:none -->
Annotate priority inline in the `handoff.yaml` `next_steps` entry (e.g. `(bug, P0)`). Order the list by priority — most urgent first. There is no automated priority filter; the order is the filter.
<!-- /tracker:none -->

## Issue Granularity

Keep issues atomic and completable in a single focused session:
- **Too big:** "Implement user authentication system"
- **Right size:** "Add JWT token validation middleware"
- **Right size:** "Create login API endpoint"
- **Right size:** "Add password hashing utility"

## Issue Dependencies

Link related issues to build a dependency graph:

<!-- tracker:beads -->
```bash
# Create a blocking dependency
bd create "Fix database connection" --blocks AES-42

# Create a child issue (subtask)
bd create "Add input validation" --parent AES-40

# Link discovered work to its origin
bd create "Fix flaky test in auth" --discovered-from AES-42
```
<!-- /tracker:beads -->
<!-- tracker:none -->
Express dependencies as ordering and inline notes in `handoff.yaml` `next_steps`. Items appear in execution order; blockers appear before blocked items. Annotate links inline:

```yaml
next_steps:
  - "Fix database connection (blocks login endpoint)"
  - "Implement login endpoint (depends on db connection)"
  - "Add input validation (subtask of login endpoint)"
  - "Fix flaky test in auth (discovered while working on login endpoint)"
```

There is no graph audit; the prose ordering is the contract.
<!-- /tracker:none -->

## User-Requested Work During Sessions

When the user requests new features, enhancements, or changes during an active session, **capture them as work items before implementing**:

### Recognition Triggers

Create new work items when user requests contain:
- New functionality ("add stacking", "implement X")
- Enhancements to existing features ("update X to support Y")
- Multiple distinct items ("do A and B")
- Scope expansion beyond current issue

### Linking Strategy

<!-- tracker:beads -->
| Scenario | Flag | Example |
|----------|------|---------|
| Enhancement to in-progress work | `--parent <current-id>` | Stacking is child of power-up system |
| Related but independent feature | `--discovered-from <current-id>` | Bug found while working |
| Extends a closed issue | `--discovered-from <closed-id>` | New capability for shipped feature |
| Completely new work | (no flag) | Unrelated feature request |
<!-- /tracker:beads -->
<!-- tracker:none -->
| Scenario | How to record | Example |
|----------|---------------|---------|
| Enhancement to in-progress work | annotate inline as "subtask of <current>" | "Stacking (subtask of power-up system)" |
| Related but independent feature | annotate as "discovered while working on <current>" | "Bug X (discovered while working on auth)" |
| Extends a closed issue | annotate as "extends <prior>" | "New shipping rule (extends checkout v2)" |
| Completely new work | no annotation | "Unrelated feature request" |
<!-- /tracker:none -->

### Workflow

1. **Pause implementation** - Don't start coding new requests immediately
2. **Create work item(s)** - One per discrete piece of work
3. **Link appropriately** - Use the linking strategy above
4. **Confirm with user** - Show created items before proceeding
5. **Mark in_progress** - Then begin implementation

<!-- tracker:beads -->
```bash
# User asks: "update power-ups to support stacking with v1/v2/v3 levels"
# While working on: AES-42 (power-up spawn system)

bd create "Implement Shield stacking (v1/v2/v3)" --type feature --parent AES-42
bd create "Implement Rapid-fire stacking (v1/v2/v3)" --type feature --parent AES-42
```
<!-- /tracker:beads -->
<!-- tracker:none -->
```yaml
# User asks: "update power-ups to support stacking with v1/v2/v3 levels"
# While working on: power-up spawn system

next_steps:
  - "Implement Shield stacking (v1/v2/v3) (subtask of power-up system)"
  - "Implement Rapid-fire stacking (v1/v2/v3) (subtask of power-up system)"
```
<!-- /tracker:none -->

### Exception: Trivial Changes

Skip work item creation for:
- Typo fixes
- Minor tweaks ("make it blue instead of green")
- Clarifications of existing issue scope

## Labels

Tag work items for filtering and organization:

<!-- tracker:beads -->
```bash
bd create "Add dark mode" --type feature -l "frontend,ui"
bd label add AES-42 "urgent" "needs-review"
bd label remove AES-42 "urgent"
bd list --label "frontend"           # Issues with this label
bd list --label-any "frontend,backend"  # OR matching
```
<!-- /tracker:beads -->
<!-- tracker:none -->
Annotate labels inline in `handoff.yaml` `next_steps` entries (e.g. `[frontend,ui]`). There is no label-based filtering; rely on prose grouping or comments. Note that classification labels (`cynefin:*`, `size:*`, `persona:*`, `triage:*`) from `work-item-templates.md` should still be applied — record them in the item's description.
<!-- /tracker:none -->

## Issue Naming Convention

Use clear, action-oriented titles:
- `Implement [component/feature]`
- `Add [functionality] to [area]`
- `Fix [bug description]`
- `Update [docs/config] for [change]`

## View the Work Queue

<!-- tracker:beads -->
```bash
bd list                    # All issues
bd ready --json            # Unblocked work (structured)
bd show <id>               # Issue details
bd dep tree <id>           # View dependency graph
```
<!-- /tracker:beads -->
<!-- tracker:none -->
Read `handoff.yaml` `next_steps` (in order) for the queue. The first item without an unfinished prerequisite is "ready". Item details live in their description; there is no separate `show` command — read the entry and any referenced doc.
<!-- /tracker:none -->

## Filtering Issues

<!-- tracker:beads -->
```bash
bd list --status open --type bug       # Open bugs
bd list --title-contains "auth"        # Search by title
bd list --no-assignee                  # Unclaimed work
bd list --created-after 2025-01-01     # Recent issues
bd list --label "frontend" --priority-max 1  # Combine filters
```
<!-- /tracker:beads -->
<!-- tracker:none -->
Filter by skimming `handoff.yaml` `next_steps` for matching annotations (e.g. `(bug)`, `[frontend]`, `(P0)`). For "recent" filtering, look at recent `entries[]` in `handoff.yaml` for items added in the last N sessions.
<!-- /tracker:none -->

## Work Item Quality

Before marking a work item as ready, apply the **self-sufficiency test**: could a fresh session read this item's description and implement it without any additional codebase research or verbal context? If not, enrich the description with more detail.

For formal templates, cynefin classification, and sizing guidance, see `rules/work-item-templates.md`.
