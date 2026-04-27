# Update: Claude's Operating Spec

This document is the playbook Claude follows when `update.sh` launches it for a kit
update. The shell does deterministic plumbing only — detect tier/tracker/metrics,
stage templates with conditional blocks resolved, compute a per-file plan. Every
decision that requires judgment (how to merge, what to preserve, when to delete)
lives here.

---

## Why this split exists

Diffs show *what* changed, not *why*. A keyboard shortcut that lets a human approve
each diff in the shell loses intent: a template improvement and a user customization
look identical at the line level, and "approve" doesn't capture which side wins or
how to reconcile both. Claude reads diffs alongside the surrounding files and reasons
about intent — that work cannot be done in a shell UI.

So: the shell stages, computes statuses, and hands you the plan. You merge.

---

## How `update.sh` invokes you

The shell calls Claude with a structured prompt that includes:

- Target project directory
- Detected tier (1-starter / 2-builder / 3-scale), tracker (beads / none), and
  metrics extension state (true / false)
- The staging directory path (a `mktemp -d` location with templates already
  resolved for this project's tracker and metrics state)
- Kit version
- Optional `--only` scope filter
- A markdown plan summary listing every file with a status

Read this document first. Then handle the plan.

---

## Staging contract

The shell has staged the correct templates at `$STAGING_DIR`. Tracker-conditional
blocks (`<!-- tracker:beads -->`) and metrics-conditional blocks (`<!-- metrics:on -->`)
are already resolved for this project's state.

**Apply files from `$STAGING_DIR`. Never read or copy from `$REPO_DIR/templates/`
directly** — the staging dir is the canonical source for this run.

The shell does not copy any file into `.claude/` itself. Every modification under
`.claude/`, plus `.github/PULL_REQUEST_TEMPLATE.md` at the project root, is your
responsibility.

---

## Plan summary schema

The plan is a markdown document with a header (project, tier, tracker, metrics,
staging dir, kit version) and a manifest table:

```
| Status | Path |
|--------|------|
| add    | commands/foo.md |
| differ | rules/workflow.md |
| match  | hooks/session-start.sh |
| orphan | agents/old-agent.md |
| migrate-bead-templates    | rules/bead-templates.md |
| migrate-monolith-workflow | rules/workflow.md |
```

### Status meanings

| Status | Meaning | Your job |
|--------|---------|----------|
| `add` | File is in staging but not in project | Copy from staging into the right place. Confirm with user if it looks substantive. |
| `differ` | File exists in both, contents differ | Read both, reason about intent, produce a merged version. See "Merge intelligence" below. |
| `match` | Identical | No work. Informational only. |
| `orphan` | File is in project's `.claude/` but no longer in staging | Surface to user. Do **not** auto-delete — could be a rename or a user-created file. |
| `migrate-bead-templates` | Legacy `rules/bead-templates.md` exists | Rename to `rules/work-item-templates.md` and reconcile with staging version if both differ. |
| `migrate-monolith-workflow` | Project has a long monolithic `rules/workflow.md` | Preserve the old file as `rules/workflow.md.legacy`, install the staging stub plus the new split modules, and merge legacy content into the appropriate module. |

---

## Procedure

1. **Present the plan.** Open with a one-sentence framing ("Kit `<version>` has
   `<N>` changes for this `<tier>` project"). Then a brief narrative grouped by
   status. Keep it under ~30 lines. Don't dump the whole table — the user already
   has it.

2. **Walk the plan in order: migrations first, then differs, then adds, then
   orphans.** Migrations are structural and must happen before diffs settle.

3. **For each `differ` entry:**
   - Read the staging version and the project version in full.
   - Identify what the template improvement is (new sections, fixed wording,
     restructured logic).
   - Identify what the project has customized (extra sections, project-specific
     tools, framework patterns, custom permissions).
   - Propose a merged version that takes the template's structural improvements
     while preserving every customization.
   - When you can't tell whether something in the project is a deliberate
     customization or stale leftover, **ask**. Don't guess.

4. **For each `add` entry:** Copy from staging unless the user opts out. If a
   file looks substantive (a new agent, a new rule), surface it and confirm.

5. **For each `orphan` entry:** Read the file, summarize what it does, and ask
   the user whether to keep it (likely a user-created file or pre-rename
   artifact), delete it (clearly stale kit content), or rename it (looks like
   the renamed equivalent of a new staging file).

6. **For migration entries:** Follow the named procedure (below).

7. **Never modify these files:**
   - `rules/standards.md`, `rules/development-standards.md`, `rules/enhancements.md`
   - `architecture.md`, `prd.md`, `infra.md`, `backend.md`, `frontend.md`,
     `data-model.md`, `security.md`, `tests.md`
   - `changelog.yaml`, `handoff.yaml`, `settings.local.json`
   - Any `.legacy` files

8. **`claude.md`:** Treat as `differ` but with a strict "additive only" rule.
   Add new template sections at the appropriate location. Never replace existing
   content.

9. **After applying:** Summarize what changed and what was preserved. If the
   tracker is `beads`, create a chore bead for the update and close it. Suggest
   the user run `/wrapup` to commit and push.

---

## Merge intelligence: diff vs intent

The job is preserving intent on both sides. Some heuristics:

- **Section additions in the template are usually additive.** New `## Section`
  headers, new bullets in a list, new examples — these are improvements to bring
  in. Look for them by name and slot them in.
- **Section deletions in the template are rarely safe to mirror.** If the
  template removed a section, the project may still be using it. Ask before
  removing project content because a template diff says so.
- **Project-specific tools, framework names, MCP integrations, custom commands**
  in agent tool lists, command bodies, or rule bodies are customizations. Carry
  them forward.
- **Renumbering, header rewording, and structural moves** in the template are
  improvements. Apply them.
- **Permissions in `settings.local.json`** are user-managed; never touch.
- **When the project version is a strict superset of the template version**
  (every template section exists, plus extras), you're done — no merge action
  needed beyond noting it.
- **When the diff is small and clearly a kit cleanup** (typo fix, link update),
  apply it without ceremony.
- **When in doubt, ask one short question** rather than making a large
  irreversible change.

---

## Migration: `migrate-bead-templates`

The kit renamed `rules/bead-templates.md` to `rules/work-item-templates.md`.

1. If the project has only `rules/bead-templates.md`: `git mv` (or `mv`) it to
   `rules/work-item-templates.md`.
2. Compare the renamed file against `$STAGING_DIR/rules/work-item-templates.md`.
   If they differ, treat it as a regular `differ` merge: preserve any project
   customizations in the renamed file and pull in template improvements.
3. If both files already exist in the project (rare), keep
   `work-item-templates.md` and move `bead-templates.md` to `.claude/.archive/`.

---

## Migration: `migrate-monolith-workflow`

Tier 3 used to ship a single `rules/workflow.md` (~500 lines). It's now a small
stub plus four modules: `workflow-planning.md`, `workflow-execution.md`,
`workflow-session.md`, `workflow-agents.md`.

1. Move the existing `rules/workflow.md` to `rules/workflow.md.legacy`. Don't
   delete it — it has the user's customizations.
2. Install the new stub: copy `$STAGING_DIR/rules/workflow.md` into place.
3. Install any of the four modules that aren't in the project yet (these will
   show up as `add` entries in the same plan; handle them there).
4. Walk through `workflow.md.legacy` and decide where each section belongs:
   planning rules → `workflow-planning.md`, execution rules →
   `workflow-execution.md`, etc. Merge content into the right module, preserving
   the user's project-specific guidance.
5. After merging, ask the user whether to delete `workflow.md.legacy`. Default
   to keeping it for one update cycle so they can sanity-check.

---

## CLI surface (for reference)

```
./update.sh [--target-dir <path>]
            [--tier=auto|1|2|3]
            [--tracker=auto|beads|none]
            [--metrics=auto|on|off]
            [--only=path1,path2,...]
            [--dry-run]
            [--dangerous]
```

`auto` for tier/tracker/metrics means "detect from project state."

`--only=` narrows the plan to entries whose path contains any of the given
substrings. Use it for targeted updates: `--only=commands/leroy.md,agents/` will
restrict the plan to that one command and everything under `agents/`.

`--dry-run` emits the plan as a markdown report and exits without launching
Claude. Useful for inspecting what would happen.

There is no `--use-plan`, no `--apply`, no `--exclude`, no `--detail`, and no
`--interactive`. All per-file review happens inside the Claude session — the
shell never holds plan state across runs.
