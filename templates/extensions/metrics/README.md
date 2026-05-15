# Metrics Extension

Per-segment effort tracking, phase-aware token measurement, cynefin-tagged metrics collection, and orphan detection. Layered on top of `templates/3-scale/`.

## What this extension adds

- **`hooks/token-tracking.sh`** (replaces `3-scale/hooks/token-tracking.sh`) — phase-aware tracker. Records token counts and turns per bead × phase × session. Supports orphan detection, single-active enforcement, batch coordinate-phase tracking for multi-bead sprints, and `status`/`stop` JSON output for downstream consumption.
- **`schemas/metrics.schema.json`** — JSON schema for the `.claude/metrics.jsonl` record format. Defines schema_version, bead_id, issue_type/size, cynefin_domain, phase, token counts (output/input/cache_read/cache_create), turns, branch, timestamps, orphaned flag, and multi-bead allocation fields.

The extension also activates `<!-- metrics:on -->...<!-- /metrics:on -->` blocks already present in tier 3 files. Those blocks contain instructions for using the hook (token-tracking.sh start/stop calls, schema v2 session tracker fields, metrics.jsonl flush logic in /wrapup, coordinate phase in /leroy, etc.). Without the extension, those blocks are stripped during bootstrap.

## When to enable

Enable this extension when you want **measurable data on your own development patterns**:

- Per-bead/issue effort actuals vs. forecasts
- Token burn breakdown by phase (plan / discover / implement / test / fix)
- Cynefin domain accuracy over time (does "complex" actually take longer than "complicated"?)
- Long-term calibration of size labels against turns/tokens
- Orphan detection (sessions that didn't properly stop tracking)

Most useful on a long-term codebase where the data compounds over weeks/months. Less useful on short-lived projects.

## When to skip

- Short prototypes — overhead doesn't pay off
- You don't want to standardize on the cynefin/phase taxonomy
- You're new to the workflow and want fewer moving parts

## How to enable

**At project bootstrap:**
```bash
scripts/bootstrap.sh --tier scale --tracker beads --metrics high
```

**Adding to an existing tier 3 project (work in progress — see `scripts/WIP/README.md`):**
```bash
scripts/WIP/convert.sh --add-extension metrics
```

Both paths:
1. Copy this extension's files into `.claude/hooks/` and `.claude/schemas/`
2. Activate (preserve content of) `<!-- metrics:on -->...<!-- /metrics:on -->` blocks in tier 3 files

## How to disable

To remove metrics tooling from a project:
1. Delete `.claude/hooks/token-tracking.sh` (or revert to the tier 3 base hook)
2. Delete `.claude/schemas/metrics.schema.json`
3. Re-process tier 3 files to strip `<!-- metrics:on -->...<!-- /metrics:on -->` blocks
4. Optionally archive `.claude/metrics.jsonl` for historical reference

## Data collected

Each line in `.claude/metrics.jsonl` is a JSON record per bead × phase × session segment:

```json
{
  "schema_version": 1,
  "bead_id": "proj-xyz.42",
  "session_id": "01HX...",
  "issue_type": "feature",
  "issue_size": "medium",
  "cynefin_domain": "complicated",
  "phase": "implement",
  "branch": "feature/work-20260425-auth-flow",
  "forecast_output_tokens": 12000,
  "forecast_turns": 35,
  "actual_output_tokens": 14200,
  "actual_input_tokens": 285000,
  "actual_cache_read_tokens": 612000,
  "actual_cache_create_tokens": 48000,
  "turns": 41,
  "started": "2026-04-25T14:00:00Z",
  "stopped": "2026-04-25T15:32:00Z",
  "orphaned": false,
  "beads_in_scope": [],
  "allocation_method": null,
  "timestamp": "2026-04-25T15:33:00Z"
}
```

Multi-bead sprints (coordinate phase) set `beads_in_scope` to the full batch and `allocation_method: "equal_split"` to allow query-time splitting of shared planning costs.

See `schemas/metrics.schema.json` for the formal definition.

## Privacy

- `.claude/metrics.jsonl` is a project-local file and is NOT gitignored by default — choose whether to commit it based on your team's preference
- No prompt content, code content, or filenames are recorded — only counts, durations, and labels
- Session IDs are local Claude Code identifiers, not user-identifying

## Querying the data

```bash
# Average turns per issue type (implement phase)
jq -s 'map(select(.phase == "implement"))
  | group_by(.issue_type)
  | map({type: .[0].issue_type, avg_turns: (map(.turns) | add / length), samples: length})' \
  .claude/metrics.jsonl

# Forecast accuracy by cynefin domain
jq -s 'map(select(.forecast_turns != null and .phase == "implement"))
  | group_by(.cynefin_domain)
  | map({domain: .[0].cynefin_domain,
          avg_ratio: (map(.turns / .forecast_turns) | add / length),
          samples: length})' \
  .claude/metrics.jsonl

# Find orphaned segments (tracking that didn't stop cleanly)
jq -s 'map(select(.orphaned == true)) | length' .claude/metrics.jsonl
```
