# Development Workflow Blueprint

Purpose: This file explains the step-by-step process the AI will follow to autonomously build and implement project features using **beads** (`bd`) for workflow tracking.

---

## 1. Session Startup

On session start, orient yourself with the current work state.

> **New to beads?** Start with just two commands: `bd create "task description"` to capture work and `bd close <id>` when it's done. The full workflow below is where you'll end up, but you don't need all of it on day one.
>
> **Don't use beads?** If you opted for `none` (no formal tracker) at bootstrap, ignore the `bd` commands below and track work in `handoff.yaml` `next_steps` and commit messages. The rest of the workflow (branching, commits, verification) still applies.

```bash
bd quickstart            # Onboard to beads (first time)
bd ready --json          # Get unblocked work as structured data
bd list --status open    # See all open issues
bd stale --days 7        # Find neglected issues
```

Review the output to understand:
- What work is ready to be claimed
- What's currently in progress (may need continuation)
- Any blockers or dependencies

Also check for a **handoff note** at `.claude/handoff.yaml` — if it exists, read it to understand where the last session left off.

### First-Time Setup (Optional)

Install Claude Code hooks for automatic context refresh:

```bash
bd setup claude          # Global installation
bd setup claude --project  # Project-only
bd setup claude --check  # Verify status
```

---

## 2. Planning with Beads

When the user requests implementation of a feature or set of changes:

### Break Work into Issues

Create **fine-grained** issues for each discrete piece of work. Smaller issues = better agent decisions and cheaper sessions.

```bash
bd create "Implement auth endpoint" --type feature
bd create "Add auth tests" --type task
bd create "Update API docs for auth" --type chore
bd create "Fix login crash" --type bug -p 0
```

### Issue Types

| Type | Use For |
|------|---------|
| `bug` | Defects, errors, crashes |
| `feature` | New functionality |
| `task` | General work items |
| `epic` | Large initiatives (parent of multiple issues) |
| `chore` | Maintenance, docs, cleanup |

### Priority Levels

Set priority with `-p` flag (0 = most urgent):

| Priority | Meaning | Example |
|----------|---------|---------|
| `-p 0` | Critical | Production down, security issue |
| `-p 1` | High | Blocking other work |
| `-p 2` | Medium | Normal feature work (default) |
| `-p 3` | Low | Nice to have |
| `-p 4` | Backlog | Future consideration |

```bash
bd create "Security vulnerability" --type bug -p 0
bd update AES-42 --priority 1  # Escalate priority
bd list --priority-min 0 --priority-max 1  # Show P0-P1 only
```

### Issue Granularity

Keep issues atomic and completable in a single focused session:
- **Too big:** "Implement user authentication system"
- **Right size:** "Add JWT token validation middleware"
- **Right size:** "Create login API endpoint"
- **Right size:** "Add password hashing utility"

### Bead Quality

Before marking an issue ready, ask: **could a fresh session pick this up with zero verbal context?** If not, add more detail to the issue.

A well-written bead includes:
- Clear acceptance criteria (what "done" looks like)
- Relevant file paths or components affected
- Any constraints or edge cases discovered during planning
- Dependencies on other issues (linked via `--blocks` or `--parent`)

### Issue Dependencies

Link related issues to build a dependency graph:

```bash
# Create a blocking dependency
bd create "Fix database connection" --blocks AES-42

# Create a child issue (subtask)
bd create "Add input validation" --parent AES-40

# Link discovered work to its origin
bd create "Fix flaky test in auth" --discovered-from AES-42
```

### User-Requested Work During Sessions

When the user requests new features, enhancements, or changes during an active session, **capture them as beads before implementing**:

#### Recognition Triggers

Create new beads when user requests contain:
- New functionality ("add stacking", "implement X")
- Enhancements to existing features ("update X to support Y")
- Multiple distinct items ("do A and B")
- Scope expansion beyond current issue

#### Linking Strategy

| Scenario | Flag | Example |
|----------|------|---------|
| Enhancement to in-progress work | `--parent <current-id>` | Stacking is child of power-up system |
| Related but independent feature | `--discovered-from <current-id>` | Bug found while working |
| Extends a closed issue | `--discovered-from <closed-id>` | New capability for shipped feature |
| Completely new work | (no flag) | Unrelated feature request |

#### Workflow

1. **Pause implementation** - Don't start coding new requests immediately
2. **Create bead(s)** - One per discrete piece of work
3. **Link appropriately** - Use `--parent` or `--discovered-from`
4. **Confirm with user** - Show created beads before proceeding
5. **Mark in_progress** - Then begin implementation

```bash
# User asks: "update power-ups to support stacking with v1/v2/v3 levels"
# While working on: aestroids-v2-sxk (power-up spawn system)

bd create "Implement Shield stacking (v1/v2/v3)" --type feature --parent aestroids-v2-sxk
bd create "Implement Rapid-fire stacking (v1/v2/v3)" --type feature --parent aestroids-v2-sxk
```

#### Exception: Trivial Changes

Skip bead creation for:
- Typo fixes
- Minor tweaks ("make it blue instead of green")
- Clarifications of existing issue scope

### Labels

Tag issues for filtering and organization:

```bash
bd create "Add dark mode" --type feature -l "frontend,ui"
bd label add AES-42 "urgent" "needs-review"
bd label remove AES-42 "urgent"
bd list --label "frontend"           # Issues with this label
bd list --label-any "frontend,backend"  # OR matching
```

### Issue Naming Convention

Use clear, action-oriented titles:
- `Implement [component/feature]`
- `Add [functionality] to [area]`
- `Fix [bug description]`
- `Update [docs/config] for [change]`

### View the Work Queue

```bash
bd list                    # All issues
bd ready --json            # Unblocked work (structured)
bd show <id>               # Issue details
bd dep tree <id>           # View dependency graph
```

### Filtering Issues

```bash
bd list --status open --type bug       # Open bugs
bd list --title-contains "auth"        # Search by title
bd list --no-assignee                  # Unclaimed work
bd list --created-after 2025-01-01     # Recent issues
bd list --label "frontend" --priority-max 1  # Combine filters
```

---

## 3. Branching Strategy

All work is done on feature branches that are merged to `main` via pull request.

### Branch Naming Convention

Create branches with a unique work ID and short description:

```
feature/<work-id>-<short-description>
fix/<work-id>-<short-description>
```

Examples:
- `feature/work-001-canvas-engine`
- `fix/work-002-collision-bug`

### Starting a Work Session

1. **Create the work branch:**
   ```bash
   # Generate a unique work ID (use timestamp or sequential number)
   WORK_ID="work-$(date +%Y%m%d-%H%M)"
   git checkout -b feature/${WORK_ID}-<description>
   ```

2. **Associate beads issues with this branch:**
   - Update issues to `in_progress` as you work on them
   - Any new issues discovered during work are automatically linked via `--discovered-from`

### During Development

- Make atomic commits as work progresses
- Reference beads issues in commit messages with `Closes: <issue-id>`
- Create new beads issues for bugs/gaps discovered during development

### Creating the Pull Request

When the feature branch is ready for merge:

1. **Push the branch** (feature-branch pushes are not gated — see [Confirmation Gates](pull-requests.md#confirmation-gates-publication-intent)):
   ```bash
   git push -u origin <branch-name>
   ```

2. **Create PR using the project template:**
   ```bash
   gh pr create --title "<type>: <description>"
   ```
   Read `.github/PULL_REQUEST_TEMPLATE.md` and fill in all sections per `rules/pull-requests.md`. The `gh` CLI auto-populates the body from the template when it exists. **[GATE]** `gh pr create` is a publication event — confirm with the user before running it. See [Confirmation Gates](pull-requests.md#confirmation-gates-publication-intent).

3. **Request human review:** After creating the PR, always request human review before merging. **NEVER merge PRs to main without explicit human approval.** **[GATE]** `gh pr merge`, `gh pr edit`, and `gh pr comment` are all gated — confirm before each.

4. **Merge strategy:** Once approved, squash and merge to keep `main` history clean.

---

## 4. Execution Process

Once the user approves the plan, execute work sequentially and autonomously.

### Issue Statuses

| Status | Meaning |
|--------|---------|
| `open` | Ready to start (default) |
| `in_progress` | Currently being worked on |
| `blocked` | Waiting on dependency or external factor |
| `deferred` | Postponed for later |
| `closed` | Completed |

### Execution Order

When implementing features, follow this order to minimize rework:

1. **Schema/data model changes** — Get the data shape right first
2. **API/service layer** — Build the interface to the data
3. **Business logic** — Implement rules and transformations
4. **Tests** — Verify correctness at each layer
5. **Documentation updates** — Keep docs in sync with reality
6. **Frontend/UI** — Build on a stable foundation

This order ensures each layer builds on a stable foundation. Skipping ahead (e.g., building UI before the API is stable) creates unnecessary rework.

### Claim and Execute

```bash
bd update <id> --status in_progress
# ... perform the work ...
bd close <id>
```

### Handling Blocked Work

If work is blocked by an external factor:

```bash
bd update AES-42 --status blocked
bd comments add AES-42 "Waiting on API team for endpoint spec"
# Issue won't appear in `bd ready` until unblocked
bd update AES-42 --status open  # Unblock when ready
```

### Reopening Closed Issues

```bash
bd reopen AES-42 --reason "Bug reappeared after deploy"
```

### During Execution

- Execute each issue in logical order
- Create commits as work progresses (see Section 6)
- **Verify before closing:** After implementing a bead, run the verification steps from its Acceptance Criteria and Testing Strategy sections before marking it done. At minimum:
  1. Run the project's test suite (if tests exist)
  2. Run the type checker / linter (if applicable)
  3. Manually verify each AC checklist item can be confirmed
  4. If any check fails, fix the issue before closing the bead
- Close issues only after verification passes
- If blocked, set status to `blocked` and add a comment explaining why

### Work Discovery

When you discover unrelated issues during execution (broken tests, bugs, tech debt), **capture them immediately** rather than ignoring:

```bash
bd create "Fix broken auth tests" --discovered-from AES-42 --type bug
bd create "Refactor duplicated validation logic" --discovered-from AES-42 --type enhancement
```

This ensures no discovered work is lost and creates an audit trail of how work unfolded.

### On Failure

If work fails:
1. Do not close the issue
2. Add context via `bd comments add <id> "Error: [description]"`
3. Create follow-up issues if needed
4. Seek user guidance before continuing

---

## 5. Self-Optimization Routine

After completing significant work, analyze if patterns should be captured.

### Analyze

Review the work just completed:
- Did the user correct your approach?
- Did you discover undocumented conventions?
- Did a command need extra flags?

### Capture Follow-ups

If you identify improvements or follow-up work:

```bash
bd create "Update [file] to document [pattern]" --type enhancement
bd create "Add [convention] to project guidance" --type docs
```

### Compare

Check against current `.md` context files (claude.md, workflow.md, etc.).

### Recommend

If a documentation update is warranted, propose the specific edit:
- **Proposed Change:** Exact text to add/remove/change
- **Reasoning:** How this improves future interactions
- **Risk:** Any new burden this introduces

It is perfectly acceptable to find no patterns worth capturing. Improve slowly and iteratively.

---

## 6. Code Commit Workflow

When work results in code changes:

### Commit Message Style

Follow Conventional Commits format:

```
feat: add user login button
fix: resolve null pointer in auth handler
docs: update API documentation for auth endpoints
refactor: extract validation logic to shared module
```

### Link to Issues

Reference the beads issue in commits when applicable:

```bash
git commit -m "feat: add login button

Closes: AES-42"
```

### Sync with Git

After completing work:

```bash
git add <specific-files>
git commit -m "feat: [description]"
bd sync
git push
```

> Always stage specific files. Avoid `git add .` — it can accidentally stage secrets, binaries, or temporary files.

### Changelog

After completing a set of features, update `changelog.md`.

---

## 7. Session Completion

Before ending a work session, complete ALL steps:

1. **File issues** for any remaining or discovered work
2. **Run quality gates** (tests, linters, builds) if code changed
3. **Close completed issues** via `bd close <id>`
4. **Push the feature branch:**
   ```bash
   git push -u origin <branch-name>
   ```
5. **Create PR if work is complete** (see Section 3: Branching Strategy). **[GATE]** Opening or updating a PR requires user confirmation — see [Confirmation Gates](pull-requests.md#confirmation-gates-publication-intent).
   - Include all beads covered in the PR description
   - Distinguish planned issues from issues created during development
6. **If work continues next session:**
   - Leave branch open, push current state
   - Document progress in commit messages
7. **Write handoff note** — Use `/wrapup` to write a structured handoff note to `.claude/handoff.yaml`. This note captures the current session's context (what was done, what's in progress, what's blocked, and recommended next steps) so the next session can pick up without asking questions.
8. **Hand off** — Provide context summary to the user

---

## 8. Agent-Assisted Workflows

When working on complex tasks, suggest and use these agent systems to improve planning and execution quality. All agent workflows track work through beads.

### When to Suggest Scribe (`/scribe`)

Suggest `/scribe` when the user needs to:
- **Set up a new project** → `/scribe setup` (populates templates, initializes beads)
- **Draft requirements** → `/scribe draft PRD for [feature]` (creates PRD + backlog items)
- **Create executive summaries** → `/scribe brief about [topic]` (two-page decision memos)
- **Run a planning session** → `/scribe plan [topic]` (facilitates goals, constraints, next steps — all tracked as beads issues)

### When to Suggest Quartermaster (`/quartermaster`)

Suggest `/quartermaster` when the user needs to:
- **Prioritize work** → `/quartermaster review backlog` (analyzes beads, recommends next items)
- **Integrate a new feature** → `/quartermaster add [feature]` (architectural fit analysis)
- **Assess code health** → `/quartermaster review tech` (gaps, tech debt, security concerns)
- **Approve and execute plans** → `/quartermaster coordinate` (structured handoff to Scribe for beads creation)

### Agent Coordination Flow

1. Quartermaster analyzes and recommends (read-only on beads)
2. When a plan is approved, Quartermaster coordinates with Scribe
3. Scribe executes all beads operations (`bd create`, `bd update`, `bd close`, `bd dep add`)
4. All work items are tracked as beads issues — no planning artifacts exist outside beads

### Recognition Triggers

Proactively suggest agents when you detect:
- New data models or schema changes → `/quartermaster`
- Cross-cutting concerns (auth, logging, caching) → `/quartermaster`
- External API integrations → `/quartermaster`
- Performance-sensitive operations → `/quartermaster`
- New feature requests needing structured PRD → `/scribe`
- Need for stakeholder communication → `/scribe brief`
- Session planning with multiple work items → `/scribe plan`
