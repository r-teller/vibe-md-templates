# update.sh — Requirements

## Purpose

Update kit-managed files in an existing Claude Code project when the upstream vibe-md-templates kit releases improvements. Shell handles detection, diffing, staging, and plan generation. LLM handles intelligent merging, project adaptation, and user-facing summaries.

## Design Principles

1. **Plan-first workflow**: `--dry-run` generates a plan file. User reviews, optionally edits, then applies. No surprise mutations.
2. **Single artifact**: The plan file contains everything — summary, manifest, embedded diffs. No cache directories or side files.
3. **LLM for presentation and merging**: Shell collects raw data. LLM summarizes for humans and handles intelligent file merges during apply.
4. **Project-aware adaptation**: When applying updates, read the project's stack (architecture.md, settings.local.json) and adapt generic templates to the project's tooling.
5. **User customizations are sacred**: Never overwrite user-managed files. Carry forward project-specific additions when updating kit files.

## File Categories

| Category | Examples | On update | On add |
|----------|---------|-----------|--------|
| **Kit-managed dirs** | commands/, agents/, skills/, hooks/ | Overwrite (merge project customizations) | Add |
| **Kit-managed rules** | workflow.md, pull-requests.md, bead-templates.md | Overwrite | Add |
| **User-managed rules** | standards.md, development-standards.md | Never overwrite | Seed if missing |
| **Content files** | architecture.md, prd.md, security.md, tests.md, backend.md, frontend.md, data-model.md, changelog.yaml, handoff.yaml, settings.local.json | Never touch | N/A |
| **claude.md** | claude.md | Merge new sections only | N/A |
| **Root files** | .github/PULL_REQUEST_TEMPLATE.md | Overwrite | Add |

## Change Actions

| Action | Meaning | Diff stored? |
|--------|---------|-------------|
| `update` | File exists in both project and template, they differ | Yes (unified diff) |
| `add` | File exists in template but not project | No |
| `orphan` | File exists in project but not template (in kit-managed dirs only) | No |
| `merge` | claude.md — show missing sections, not full diff | Yes (section list) |

## Hash System

- Every change gets a deterministic 7-char hex hash derived from the file's relative path
- Hash is stable (same file path = same hash across runs)
- Hashes are used as identifiers in `--detail`, `--apply`, `--exclude`
- Generated via: `printf '%s' "$rel" | cksum | awk '{printf "%07x", $1}'`

## CLI Interface

```
update.sh [options]

Options:
  --target <path>             Project directory (default: cwd)
  --tier <starter|builder|scale>  Override auto-detection
  --tracker <beads|github|none>   Override auto-detection
  --dry-run                   Generate plan file + LLM summary (no modifications)
  --use-plan <file>           Use saved plan for --detail, --apply, --exclude, or full apply
  --detail <hash,...>         Explain specific changes via LLM (requires --use-plan)
  --apply <hash,...>          Apply only these changes (requires --use-plan)
  --exclude <hash,...>        Apply all changes except these (requires --use-plan)
  --dangerous                 Pass --dangerously-skip-permissions to Claude
```

## Modes of Operation

### 1. Dry Run (`--dry-run`)

**Shell does:**
1. Detect tier from project files (architecture.md → Scale, security.md/agents → Builder, prd.md → Starter)
2. Detect tracker from project files (.beads/ or bead-templates.md → beads, workflow.md content → github, else → none)
3. Stage templates to temp dir, strip tracker blocks for detected tracker
4. Diff each kit-managed file: project version vs staged template
5. Detect orphans: files in project's kit dirs not in template
6. Detect missing user-managed rules that should be seeded
7. Check claude.md for missing sections (not full diff)
8. Build manifest with hashes

**LLM does (via `claude -p`):**
- Receive compact manifest (hash|action|file|lines per entry)
- Generate human-readable summary: narrative paragraph + grouped changes by area + orphan classification + stats line
- Output is plain text with 2-space indentation, no markdown headers

**Plan file contains:**
- Header: generated timestamp, kit version, tier, tracker, target
- LLM summary (same as terminal output)
- Editable manifest table (markdown table, user can delete rows)
- Instructions for `--detail`, `--apply`, `--exclude`
- User-managed files list
- Embedded diffs at bottom in HTML comment blocks: `<!-- BEGIN_DIFF {hash} -->` / `<!-- END_DIFF {hash} -->`

**Terminal shows:**
- Same LLM summary as plan file
- Plan file path
- Next-step commands with full paths

**If no changes:** Print "Already up to date" and exit.

### 2. Detail (`--use-plan <file> --detail <hash,...>`)

**Shell does:**
- Read manifest line for each hash from plan file
- Read embedded diff from plan file's DIFF_DATA section
- For orphans without diffs: read the actual file from the project (first 60 lines)

**LLM does (via `claude -p`):**
- For `update` entries: explain the diff — group by theme, under 10 bullet points
- For `merge` entries: explain what each missing section provides — one sentence per section, note this is additive only
- For `orphan` entries: analyze the file contents — what it does, user-created vs old kit, recommend keep/delete/review
- For `add` entries: explain what the new file provides based on filename/path

**Multiple hashes:** Process sequentially with separator between each.

### 3. Apply (`--use-plan <file>` or direct)

**Shell does:**
1. If `--use-plan` provided: re-detect and re-diff, then filter manifest to only hashes present in plan's manifest table. Deleted rows are skipped.
2. If `--apply` provided: further filter to only requested hashes
3. If `--exclude` provided: further filter to remove excluded hashes
4. Read user context: enhancements.md, development-standards.md, standards.md
5. Read project stack: architecture.md or infra.md (first 80 lines), settings.local.json
6. Build prompt with: diffs, new files, orphans, user context, stack context, file category rules, procedure

**LLM does (interactive Claude session):**
- For each kit-managed update: read CURRENT project version + NEW staged version, merge project-specific additions into new template structure
- For new files: copy from staging
- For claude.md: merge new sections, preserve all existing content
- For orphans: classify as kit rename vs user-created, ask before deleting uncertain files
- For .github/PULL_REQUEST_TEMPLATE.md: copy to project root
- Adapt templates to project stack (add MCP tools, framework patterns from architecture.md)
- Respect enhancements.md — user retro findings override kit defaults
- Summarize results

### 4. Apply/Exclude filtering

`--apply <hash,...>`: Create temp copy of plan with only matching manifest rows, use that as the plan.

`--exclude <hash,...>`: Create temp copy of plan with matching manifest rows removed, use that as the plan.

Both modify the plan fed to the filter step, then fall through to normal apply.

## Tracker Stripping

Template files use `<!-- tracker:beads/github/none -->` markers. During staging:
1. Copy all template files to a temp directory
2. Run awk to keep only the detected tracker's content, strip markers and other variants
3. Remove bead-templates.md entirely for non-beads trackers
4. All subsequent operations (diff, apply) use the stripped staging versions

Portable awk (no gawk extensions):
```awk
BEGIN { printing = 1 }
/^<!-- tracker:[a-z]+ -->/ {
    split($0, parts, ":")
    sub(/ .*/, "", parts[2])
    if (parts[2] == keep) { printing = 1 } else { printing = 0 }
    next
}
/^<!-- \/tracker:[a-z]+ -->/ { printing = 1; next }
printing { print }
```

## Tier Detection

| Signal | Tier |
|--------|------|
| `.claude/architecture.md` exists | Scale |
| `.claude/security.md` or `.claude/agents/` exists | Builder |
| `.claude/prd.md` exists | Starter |

## Tracker Detection

| Signal | Tracker |
|--------|---------|
| `.claude/rules/bead-templates.md` or `.beads/` exists | beads |
| `rules/workflow.md` contains "GitHub Issues" | github-issues |
| Otherwise | none |

## Error Handling

- `claude -p` failures: check exit code AND grep for `^Error:` in output. Fail with message showing Claude's output.
- Pipe prompts via stdin (`echo "$PROMPT" | claude -p`), never as positional args (variadic flags like `--allowedTools` consume them).
- Missing prerequisites (claude CLI, .claude/ dir, template dir): fail early with actionable message.
- `set -euo pipefail` throughout. Use `|| true` in subshells where diff exit code 1 is expected.
- Process substitution (`< <(find ...)`) instead of `find | while` to avoid subshell array loss.

## Output Style

- Colors: info=cyan, ok=green, warn=yellow, fail=red, dim for secondary text
- LLM summaries: plain text, 2-space indentation, no markdown formatting
- Plan file: markdown for manifest table, HTML comments for embedded diffs
- Terminal next-step commands: green with full absolute paths
