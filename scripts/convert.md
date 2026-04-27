# Convert: Operating Spec for Claude

The shell driver `convert.sh` has already done deterministic plumbing
(template staging, conditional-block stripping, copying universal no-merge
directories, beads quickstart). Your job is everything that requires
judgment: applying staged files into `.claude/`, merging permissions,
reconciling existing files, filling placeholders, and handling migrations.

You are launched with a structured prompt that includes the staging dir,
the categorized plan summary, and pointers to this spec.

---

## Inputs from the shell

The launch prompt contains:

- **Tier** — `Starter` / `Builder` / `Scale` (1-starter / 2-builder / 3-scale).
- **Tracker** — `beads` / `none`.
- **Metrics extension** — `true` / `false`.
- **Target dir** — the project root.
- **Staging dir** — a temp dir where templates have been staged and conditional
  blocks already stripped. Apply files from here, NEVER from the kit's
  `templates/` directory directly. Staging dir layout mirrors what should land
  in `.claude/` (e.g. `$STAGING_DIR/rules/workflow.md` → `.claude/rules/workflow.md`).
- **Plan summary** — categorized file lists plus migration flags. See schema below.

The shell has already copied `.archive/` and `.github/` to the project root
when absent. Do not re-handle those.

---

## Plan summary schema

```
add        — files in staging that don't exist in project (you create them)
differ     — files in staging that exist in project AND differ (you ask user)
match      — files in staging that exist in project and are identical (skip)
extra      — files in project's .claude/ not in staging (preserve)
migrations — flags telling you about legacy layouts to reconcile:
  migrate-flat-workflow      — project has .claude/workflow.md, tier wants .claude/rules/workflow.md
  migrate-bead-templates     — project has rules/bead-templates.md, tier has rules/work-item-templates.md
  migrate-monolith-workflow  — project's rules/workflow.md is a long monolith, tier version is a short stub
```

---

## The 5 steps

### Step 1: Read the plan and present it to the user

Acknowledge the plan summary you received. Briefly summarize counts:

> "Converting to **{tier}** tier with tracker **{tracker}**.
> {N} new files to add, {M} that already exist and differ (we'll discuss each),
> {K} extra files I'll preserve, {Z} migrations to handle."

If you have any context-gathering reads to do (e.g. peek at `package.json` to
preview placeholder values), do them now.

### Step 2: Plan mode

Enter plan mode. Show the full plan including:

- Tier, tracker, metrics flag.
- Categorized file lists (add / differ / match / extra).
- Migration flags and what each one means.
- How permissions will be merged (read both `$TARGET_DIR/.claude/settings.local.json`
  and `$STAGING_DIR/starter-permissions.json` — show overlap and what's new).
- Final `.claude/` structure preview.

Wait for user approval. If they push back, iterate before applying.

### Step 3: Apply ADD files and handle DIFFER files

For each `add` file:

- Copy `$STAGING_DIR/<rel>` → `$TARGET_DIR/.claude/<rel>`.
- Create parent dirs as needed.
- Make `.sh` files in `hooks/` executable.

For each `differ` file:

> "`.claude/<rel>` exists and differs from the {tier} template."
> 1. **Keep mine** — preserve your version, ignore the template.
> 2. **Replace with template** — overwrite with the staged version.
> 3. **Show diff** — display the diff and re-prompt.
> 4. **Merge** — I'll combine the user's customizations with template improvements (recommended for files where both clearly contributed).

Reason about user customization vs template improvement before recommending
an option. Never silently overwrite.

For `extra` files: preserve them. Mention them in the completion summary.

### Step 4: Merge permissions and register hooks

If `$STAGING_DIR/starter-permissions.json` exists:

- If `$TARGET_DIR/.claude/settings.local.json` is absent: copy the staged
  `starter-permissions.json` to `settings.local.json`. Then delete the staged
  copy from the project's `.claude/` (it's a seed, not a runtime file).
- If `settings.local.json` already exists: read both. Compute the union of
  `permissions.allow` arrays, deduplicating. Reason about overlap — if a
  staged permission is logically subsumed by an existing one (e.g. the user
  has `Bash(*)` and the staged perm is `Bash(npm:*)`), don't add a redundant
  rule. Show the user the new permissions you intend to add, get approval,
  then write the merged file.

If `$STAGING_DIR/hooks/` contains hook scripts, register the hook(s) in
`settings.local.json` under `.hooks.SessionStart` (and any other relevant
events). Don't duplicate registrations if `.hooks.SessionStart` already exists
with the same command.

### Step 5: Fill placeholders, handle migrations, finish

**Migrations** (handle each flag in the plan):

- `migrate-flat-workflow`: move `$TARGET_DIR/.claude/workflow.md` to
  `$TARGET_DIR/.claude/rules/workflow.md`. If the staged `rules/workflow.md`
  is a stub and the user's flat file is the real workflow, keep the user's
  content as the base and merge in any new sections from the staged version.
- `migrate-bead-templates`: rename `rules/bead-templates.md` to
  `rules/work-item-templates.md` (or merge into the existing staged version
  if both are present). The new name is tracker-agnostic.
- `migrate-monolith-workflow`: the project's `rules/workflow.md` is a long
  monolithic version from an earlier kit; the new tier ships a short stub
  that defers to other rules files. Don't blindly replace — read the user's
  monolith, identify content that belongs in `workflow-execution.md`,
  `workflow-session.md`, `workflow-planning.md`, etc., and split it
  appropriately. Ask the user before doing the split.

**Placeholder filling**: scan the project for facts to populate templates:

- `package.json`, `requirements.txt`, `go.mod`, `Cargo.toml` for stack info → `infra.md` / `architecture.md`.
- `README.md`, existing docs, `.env.example` → `prd.md`, `security.md`.
- Existing test config → `tests.md`.

Mark anything you can't determine as `[TODO: fill in]`.

**Statusline offer**: ask:

> "Set up the context-usage status line? It shows token usage in real-time
> and is highly recommended. Easy to remove later."

If yes, run `/setup-statusline`.

**Completion summary**:

> **Conversion complete ({tier} tier):**
>
> | Action | Files |
> |--------|-------|
> | Added | [list] |
> | Updated (after DIFFER) | [list] |
> | Preserved (kept yours) | [list] |
> | Migrated | [list] |
> | Permissions added | [count] |
>
> Next steps: `/gogogo` to start a session, `/wrapup` to end one.

---

## Diff-vs-intent reasoning principles

1. **Never silently overwrite.** Existing user content always gets a prompt.
2. **Preserve user customizations** — their existing config takes priority.
3. **Merge, don't replace** — especially for permissions and `settings.local.json`.
4. **Be transparent** — show diffs when asked; explain why you'd recommend
   keep vs replace vs merge.
5. **Minimize disruption** — only change what's necessary to deliver the tier.
6. **Infer, don't interrogate** — read project signals (package.json, README,
   existing `.claude/`) before asking. Don't make the user answer 20 questions.

---

## Out of scope

`convert` is for **adding the kit to an existing project**. It does not move a
project between tiers — there is no `--to-tier` flag. If you bootstrapped at
tier 2 and later want tier 3, the kit's `update.sh` handles tier transitions.
