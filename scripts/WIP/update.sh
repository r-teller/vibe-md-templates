#!/bin/bash
# =============================================================================
# update.sh — Stage kit templates and hand off to Claude for intelligent merge
# =============================================================================
#
# Thin orchestrator: shell does deterministic plumbing (detect, stage, plan).
# Claude does all per-file decisions (merge, preserve, rename, delete).
#
# Usage: ./update.sh [--target-dir <path>] [--tier=auto|1|2|3]
#                    [--tracker=auto|beads|none]
#                    [--metrics=auto|off|low|medium|high]
#                    [--only=path1,path2,...] [--dry-run] [--dangerous]
# See scripts/WIP/update.md for Claude's operating spec.
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

TARGET_DIR="$(pwd)"
TIER_ARG="auto"
TRACKER_ARG="auto"
METRICS_ARG="auto"
ONLY_FILTER=""
DRY_RUN=false
DANGEROUS=false

RED='\033[0;31m' ; GREEN='\033[0;32m' ; YELLOW='\033[1;33m'
CYAN='\033[0;36m' ; BOLD='\033[1m' ; DIM='\033[2m' ; NC='\033[0m'

info()  { printf "%b\n" "${CYAN}${BOLD}[info]${NC}  $1"; }
ok()    { printf "%b\n" "${GREEN}${BOLD}[ok]${NC}    $1"; }
warn()  { printf "%b\n" "${YELLOW}${BOLD}[warn]${NC}  $1"; }
fail()  { printf "%b\n" "${RED}${BOLD}[fail]${NC}  $1"; exit 1; }

usage() {
    cat <<'HELP'
update.sh — Stage kit templates and hand off to Claude for intelligent merge

USAGE
  ./update.sh [options]

OPTIONS
  --target-dir <path>          Project directory (default: cwd)
  --tier=auto|1|2|3            Tier to apply (default: auto-detect)
  --tracker=auto|beads|none    Tracker variant (default: auto-detect)
  --metrics=auto|off|low|medium|high
                               Metrics granularity (default: auto-detect)
                                 off  = no metrics
                                 high = per-bead segments + coordinate-phase tracking
                                 low, medium = reserved for future, not yet implemented
  --only=path1,path2,...       Restrict plan to these relative paths (substring match)
  --dry-run                    Emit plan summary, do not launch Claude
  --dangerous                  Pass --dangerously-skip-permissions to Claude
  --help, -h                   Show this help

NOTES
  This is a thin orchestrator. The shell stages templates and computes a
  per-file plan (add/differ/match/orphan/migrate-*). Claude consumes the plan
  and does all reasoning about how to merge each file with the user's local
  customizations. See scripts/WIP/update.md for Claude's operating spec.

  BREAKING: previous in-shell review/plan-file flags have been removed.
  All per-file review now happens inside the Claude session.
HELP
}

# --- Arguments ---------------------------------------------------------------
while [ $# -gt 0 ]; do
    case "$1" in
        --target-dir)    TARGET_DIR="$2"; shift 2 ;;
        --target-dir=*)  TARGET_DIR="${1#*=}"; shift ;;
        --tier=*)        TIER_ARG="${1#*=}"; shift ;;
        --tracker=*)     TRACKER_ARG="${1#*=}"; shift ;;
        --metrics=*)     METRICS_ARG="${1#*=}"; shift ;;
        --only=*)        ONLY_FILTER="${1#*=}"; shift ;;
        --dry-run)       DRY_RUN=true; shift ;;
        --dangerous)     DANGEROUS=true; shift ;;
        -h|--help)       usage; exit 0 ;;
        *)               fail "Unknown option: $1. Use --help for usage." ;;
    esac
done

case "$TIER_ARG" in
    auto|1|2|3) ;;
    *) fail "Invalid --tier=$TIER_ARG. Use auto, 1, 2, or 3." ;;
esac
case "$TRACKER_ARG" in
    auto|beads|none) ;;
    *) fail "Invalid --tracker=$TRACKER_ARG. Use auto, beads, or none." ;;
esac
case "$METRICS_ARG" in
    auto|off|high) ;;
    low|medium)
        fail "--metrics=$METRICS_ARG is reserved for future use and not yet implemented. Use --metrics=off, --metrics=high, or --metrics=auto." ;;
    *)
        fail "Invalid --metrics=$METRICS_ARG. Use auto, off, low (reserved), medium (reserved), or high." ;;
esac

[ -d "$TARGET_DIR" ] || fail "Target directory does not exist: $TARGET_DIR"
TARGET_DIR="$(cd "$TARGET_DIR" && pwd)"
[ -d "$TARGET_DIR/.claude" ] || fail "No .claude/ in $TARGET_DIR. Use bootstrap.sh for new projects."
[ "$DRY_RUN" = true ] || command -v claude >/dev/null 2>&1 || fail "Claude Code is not installed."

# --- Stripping helpers (block markers in templates) --------------------------
strip_tracker_blocks() {
    local file="$1" keep="$2"
    local temp; temp=$(mktemp)
    awk -v keep="$keep" '
    BEGIN { p = 1 }
    /^[[:space:]>]*(#[[:space:]]+)?<!-- tracker:[a-z]+ -->/ {
        split($0, a, ":"); sub(/ .*/, "", a[2])
        p = (a[2] == keep); next
    }
    /^[[:space:]>]*(#[[:space:]]+)?<!-- \/tracker:[a-z]+ -->/ { p = 1; next }
    p { print }
    ' "$file" > "$temp"
    mv "$temp" "$file"
}

strip_metrics_blocks() {
    local file="$1" enabled="$2"
    local temp; temp=$(mktemp)
    if [ "$enabled" = "true" ]; then
        grep -v -E '^[[:space:]]*(#[[:space:]]+)?<!-- /?metrics:on -->[[:space:]]*$' "$file" > "$temp"
    else
        awk '
        /^[[:space:]]*(#[[:space:]]+)?<!-- metrics:on -->[[:space:]]*$/ { in_block = 1; next }
        /^[[:space:]]*(#[[:space:]]+)?<!-- \/metrics:on -->[[:space:]]*$/ { in_block = 0; next }
        !in_block { print }
        ' "$file" > "$temp"
    fi
    mv "$temp" "$file"
}

# --- Detect tier -------------------------------------------------------------
detect_tier() {
    if   [ -f "$TARGET_DIR/.claude/architecture.md" ]; then echo "3-scale"
    elif [ -f "$TARGET_DIR/.claude/security.md" ] || [ -d "$TARGET_DIR/.claude/agents" ]; then echo "2-builder"
    elif [ -f "$TARGET_DIR/.claude/prd.md" ]; then echo "1-starter"
    else echo ""
    fi
}

case "$TIER_ARG" in
    1) TIER="1-starter" ;;
    2) TIER="2-builder" ;;
    3) TIER="3-scale" ;;
    auto) TIER="$(detect_tier)" ;;
esac
[ -n "$TIER" ] || fail "Could not detect tier from $TARGET_DIR/.claude/. Pass --tier=1|2|3."
case "$TIER" in
    1-starter) TIER_NAME="Starter" ;;
    2-builder) TIER_NAME="Builder" ;;
    3-scale)   TIER_NAME="Scale"   ;;
esac
TEMPLATE_DIR="$REPO_DIR/templates/$TIER"
[ -d "$TEMPLATE_DIR" ] || fail "Template directory missing: $TEMPLATE_DIR"

# --- Detect tracker ----------------------------------------------------------
detect_tracker() {
    if [ -d "$TARGET_DIR/.beads" ]; then echo "beads"; return; fi
    for wf in workflow.md workflow-execution.md workflow-planning.md workflow.md.legacy; do
        local p="$TARGET_DIR/.claude/rules/$wf"
        if [ -f "$p" ] && grep -qE '(^|[^a-zA-Z])bd ' "$p" 2>/dev/null; then
            echo "beads"; return
        fi
    done
    echo "none"
}

if [ "$TRACKER_ARG" = "auto" ]; then
    TRACKER="$(detect_tracker)"
else
    TRACKER="$TRACKER_ARG"
fi
case "$TRACKER" in
    beads) TRACKER_KEY="beads" ;;
    none)  TRACKER_KEY="none"  ;;
esac

# --- Detect metrics ----------------------------------------------------------
detect_metrics() {
    if [ -f "$TARGET_DIR/.claude/schemas/metrics.schema.json" ]; then echo "true"; return; fi
    if [ -f "$TARGET_DIR/.claude/hooks/token-tracking.sh" ]; then
        local n
        n=$(wc -l < "$TARGET_DIR/.claude/hooks/token-tracking.sh" | tr -d ' ')
        [ "${n:-0}" -gt 100 ] && { echo "true"; return; }
    fi
    echo "false"
}

case "$METRICS_ARG" in
    high) METRICS_ENABLED="true";  METRICS_LEVEL="high" ;;
    off)  METRICS_ENABLED="false"; METRICS_LEVEL="off" ;;
    auto)
        METRICS_ENABLED="$(detect_metrics)"
        [ "$METRICS_ENABLED" = "true" ] && METRICS_LEVEL="high" || METRICS_LEVEL="off"
        ;;
esac

KIT_VERSION=$(git -C "$REPO_DIR" describe --tags --always 2>/dev/null || echo "unknown")

info "Project:  $TARGET_DIR"
info "Tier:     $TIER_NAME"
info "Tracker:  $TRACKER"
info "Metrics:  $METRICS_LEVEL"
info "Kit:      $KIT_VERSION"
echo ""

# --- Stage templates ---------------------------------------------------------
STAGING_DIR=$(mktemp -d)
trap 'rm -rf "$STAGING_DIR"' EXIT

cp -r "$TEMPLATE_DIR"/* "$STAGING_DIR/" 2>/dev/null || true
for d in .archive .github; do
    [ -d "$TEMPLATE_DIR/$d" ] && cp -r "$TEMPLATE_DIR/$d" "$STAGING_DIR/"
done

# Layer metrics extension when enabled (tier 3 only)
if [ "$METRICS_ENABLED" = "true" ] && [ "$TIER" = "3-scale" ]; then
    EXT_DIR="$REPO_DIR/templates/extensions/metrics"
    if [ -d "$EXT_DIR" ]; then
        [ -f "$EXT_DIR/hooks/token-tracking.sh" ] && {
            mkdir -p "$STAGING_DIR/hooks"
            cp "$EXT_DIR/hooks/token-tracking.sh" "$STAGING_DIR/hooks/token-tracking.sh"
        }
        [ -f "$EXT_DIR/schemas/metrics.schema.json" ] && {
            mkdir -p "$STAGING_DIR/schemas"
            cp "$EXT_DIR/schemas/metrics.schema.json" "$STAGING_DIR/schemas/metrics.schema.json"
        }
    fi
fi

while IFS= read -r f; do
    grep -q '<!-- tracker:' "$f" 2>/dev/null && strip_tracker_blocks "$f" "$TRACKER_KEY"
    grep -q '<!-- /\?metrics:on -->' "$f" 2>/dev/null && strip_metrics_blocks "$f" "$METRICS_ENABLED"
done < <(find "$STAGING_DIR" \( -name "*.md" -o -name "*.yaml" \) 2>/dev/null)

ok "Templates staged: $STAGING_DIR"

# --- Build plan --------------------------------------------------------------
declare -a PLAN_STATUS=() PLAN_PATH=()

# Apply --only filter to a relative path; returns 0 if kept, 1 if filtered out.
only_keep() {
    local rel="$1"
    [ -z "$ONLY_FILTER" ] && return 0
    local IFS=','
    for pat in $ONLY_FILTER; do
        [ -z "$pat" ] && continue
        case "$rel" in
            *"$pat"*) return 0 ;;
        esac
    done
    return 1
}

record() {
    local status="$1" rel="$2"
    only_keep "$rel" || return 0
    PLAN_STATUS+=("$status")
    PLAN_PATH+=("$rel")
}

# Files staged in the kit, compared to the project's .claude/ (or root for .github/)
while IFS= read -r src; do
    rel="${src#$STAGING_DIR/}"
    case "$rel" in
        .github/*)
            dest="$TARGET_DIR/$rel"
            ;;
        .archive/*)
            # .archive is install-only; skip from update plan
            continue
            ;;
        *)
            dest="$TARGET_DIR/.claude/$rel"
            ;;
    esac
    if [ -f "$dest" ]; then
        if cmp -s "$src" "$dest"; then
            record "match" "$rel"
        else
            record "differ" "$rel"
        fi
    else
        record "add" "$rel"
    fi
done < <(find "$STAGING_DIR" -type f | sort)

# Orphans: files present in the project's .claude/ but not in staging.
# Limited to kit-managed directories so user content (architecture.md etc.) is left alone.
KIT_DIRS="commands agents skills hooks rules schemas"
for dir in $KIT_DIRS; do
    [ -d "$TARGET_DIR/.claude/$dir" ] || continue
    while IFS= read -r dest; do
        rel="${dest#$TARGET_DIR/.claude/}"
        # Skip user-managed rules
        case "$rel" in
            rules/standards.md|rules/development-standards.md) continue ;;
            rules/workflow.md.legacy) continue ;;
        esac
        [ -f "$STAGING_DIR/$rel" ] || record "orphan" "$rel"
    done < <(find "$TARGET_DIR/.claude/$dir" -type f 2>/dev/null)
done

# Migration: legacy bead-templates.md -> work-item-templates.md
if [ -f "$TARGET_DIR/.claude/rules/bead-templates.md" ] \
   && [ -f "$STAGING_DIR/rules/work-item-templates.md" ]; then
    record "migrate-bead-templates" "rules/bead-templates.md"
fi

# Migration: monolithic workflow.md -> split modules
if [ -f "$TARGET_DIR/.claude/rules/workflow.md" ] \
   && [ -f "$STAGING_DIR/rules/workflow.md" ]; then
    proj_lines=$(wc -l < "$TARGET_DIR/.claude/rules/workflow.md" | tr -d ' ')
    stub_lines=$(wc -l < "$STAGING_DIR/rules/workflow.md" | tr -d ' ')
    if [ "${proj_lines:-0}" -gt 50 ] && [ "${stub_lines:-0}" -lt 30 ]; then
        record "migrate-monolith-workflow" "rules/workflow.md"
    fi
fi

# Tally
N_ADD=0; N_DIFFER=0; N_MATCH=0; N_ORPHAN=0; N_MIG=0
for s in "${PLAN_STATUS[@]+"${PLAN_STATUS[@]}"}"; do
    case "$s" in
        add)     N_ADD=$((N_ADD+1)) ;;
        differ)  N_DIFFER=$((N_DIFFER+1)) ;;
        match)   N_MATCH=$((N_MATCH+1)) ;;
        orphan)  N_ORPHAN=$((N_ORPHAN+1)) ;;
        migrate-*) N_MIG=$((N_MIG+1)) ;;
    esac
done
TOTAL=${#PLAN_STATUS[@]}

ok "Plan: $N_ADD add, $N_DIFFER differ, $N_MATCH match, $N_ORPHAN orphan, $N_MIG migrate ($TOTAL total)"

# --- Render plan as markdown -------------------------------------------------
render_plan() {
    cat <<HEADER
# Update Plan

Generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ")
Kit version: $KIT_VERSION
Tier: $TIER_NAME ($TIER)
Tracker: $TRACKER
Metrics: $METRICS_LEVEL
Target: $TARGET_DIR
Staging: $STAGING_DIR
${ONLY_FILTER:+Only: $ONLY_FILTER}

## Summary

- add: $N_ADD
- differ: $N_DIFFER
- match: $N_MATCH
- orphan: $N_ORPHAN
- migrate: $N_MIG
- total: $TOTAL

## Files

| Status | Path |
|--------|------|
HEADER
    for i in "${!PLAN_STATUS[@]}"; do
        printf "| %s | %s |\n" "${PLAN_STATUS[$i]}" "${PLAN_PATH[$i]}"
    done
}

# --- Dry-run: emit plan and exit ---------------------------------------------
if [ "$DRY_RUN" = true ]; then
    echo ""
    render_plan
    echo ""
    exit 0
fi

if [ "$TOTAL" -eq 0 ]; then
    ok "Already up to date — kit $KIT_VERSION."
    exit 0
fi

# --- Build launch prompt for Claude ------------------------------------------
PLAN_MARKDOWN="$(render_plan)"
ONLY_LINE=""
[ -n "$ONLY_FILTER" ] && ONLY_LINE="- Scope filter (--only): $ONLY_FILTER"

P=$(cat <<EOF
You are running the kit update workflow for an existing Claude Code project.
The shell does deterministic plumbing only — all per-file merge decisions are YOUR job.

Operating spec: read $SCRIPT_DIR/update.md FIRST. It is your authoritative playbook.

CONTEXT
- Target project:    $TARGET_DIR
- Tier:              $TIER_NAME ($TIER)
- Tracker:           $TRACKER
- Metrics:           $METRICS_LEVEL
- Kit version:       $KIT_VERSION
- Staging directory: $STAGING_DIR
$ONLY_LINE

STAGING CONTRACT
The shell has staged the correct templates at $STAGING_DIR with tracker-conditional
and metrics-conditional blocks already resolved. Apply files from $STAGING_DIR —
never from $REPO_DIR/templates/.

PLAN STATUSES
  add                       — not in project; copy from staging
  differ                    — exists in project and differs; you reason about merge
  match                     — identical; no work needed (informational)
  orphan                    — in project but no longer in staging; surface, don't auto-delete
  migrate-bead-templates    — rename rules/bead-templates.md -> rules/work-item-templates.md
  migrate-monolith-workflow — preserve old workflow.md as .legacy, install split modules

PLAN
$PLAN_MARKDOWN

Follow the procedure in update.md: present the plan, handle each entry by status,
preserve user customizations, ask when uncertain, and never modify user-managed files.
EOF
)

cd "$TARGET_DIR"

CLAUDE_ARGS=()
[ "$DANGEROUS" = true ] && CLAUDE_ARGS+=("--dangerously-skip-permissions")

echo ""
printf "%b\n" "${YELLOW}${BOLD}=== BREAKING REWRITE ===${NC}"
printf "%b\n" "${DIM}Previous in-shell review and plan-file flags have been removed."
printf "%b\n" "Per-file review now happens inside Claude.${NC}"
echo ""
[ "$DANGEROUS" = true ] && printf "%b\n" "${RED}${BOLD}=== DANGEROUS MODE ===${NC}" && echo ""
printf "%b\n" "${BOLD}Launching Claude to apply $TOTAL plan entries...${NC}"
echo ""

exec claude "${CLAUDE_ARGS[@]}" "$P"
