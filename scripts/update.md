# Update: Kit File Upgrades

Update kit-managed files in an existing project when the upstream templates improve. Shell detects what changed, LLM handles intelligent merging.

---

## Quick Start

```bash
# 1. Preview what would change
./scripts/update.sh --dry-run

# 2. Review the plan, inspect specific changes
./scripts/update.sh --use-plan plan.md --detail <hash>

# 3. Apply (edit the plan first to remove unwanted changes)
./scripts/update.sh --use-plan plan.md
```

---

## Workflow

### Step 1: Generate a plan

```bash
./scripts/update.sh --target ~/my-project --dry-run
```

This auto-detects your tier and tracker, diffs your project against the latest templates, and generates:
- **Terminal**: LLM-written narrative summary with change hashes
- **Plan file**: `update-plan-{tier}-{timestamp}.md` with editable manifest + embedded diffs

### Step 2: Review changes

Inspect any change by hash:

```bash
# Single change
./scripts/update.sh --use-plan plan.md --detail a3f2c1

# Multiple changes
./scripts/update.sh --use-plan plan.md --detail a3f2c1,18c6bf07
```

For updates: shows unified diff + LLM explanation of what changed and why.
For merges: shows missing sections + what each provides.
For orphans: shows file contents + LLM analysis (user-created vs old kit artifact).

### Step 3: Edit the plan (optional)

Open the plan file and delete manifest table rows for changes you don't want:

```markdown
| Hash | Action | File | Lines |
|------|--------|------|-------|
| `a3f2c1` | update | `commands/leroy.md` | 107 |
~~| `ec47e87f` | orphan | `agents/adjutant/adjutant-review.md` | 243 |~~  ← delete this row to keep the file
```

### Step 4: Apply

```bash
# Apply everything remaining in the plan
./scripts/update.sh --use-plan plan.md

# Apply only specific changes
./scripts/update.sh --use-plan plan.md --apply a3f2c1,18c6bf07

# Apply all except specific changes
./scripts/update.sh --use-plan plan.md --exclude ec47e87f,eb9a9e8d

# Skip the plan, detect and apply directly
./scripts/update.sh
```

Claude reads your project's stack (architecture.md, settings.local.json) and adapts templates to your tooling — adding MCP tools, framework-specific patterns, and preserving project customizations.

---

## What Gets Updated

| Category | Files | Behavior |
|----------|-------|----------|
| **Kit infrastructure** | commands/, agents/, skills/, hooks/ | Updated from templates. Project customizations merged in. |
| **Kit rules** | workflow.md, pull-requests.md, work-item-templates.md | Updated from templates. |
| **User rules** | standards.md, development-standards.md | Seeded if missing. Never overwritten. |
| **Content** | architecture.md, prd.md, security.md, tests.md, etc. | Never touched. |
| **claude.md** | claude.md | New sections merged. Existing content preserved. |

### Why user rules are safe

`/wrapup` retro findings go to `standards.md`, `development-standards.md`, and `enhancements.md`. These files are never overwritten by update — only seeded if they don't exist yet.

---

## Options

```
--target <path>              Project directory (default: cwd)
--tier <starter|builder|scale>   Override auto-detection
--tracker <beads|github|none>    Override auto-detection
--dry-run                    Generate plan, don't modify anything
--use-plan <file>            Use a saved plan file
--detail <hash,...>          Explain specific changes (requires --use-plan)
--apply <hash,...>           Apply only these changes (requires --use-plan)
--exclude <hash,...>         Apply all except these (requires --use-plan)
--dangerous                  Skip Claude permission prompts
```
