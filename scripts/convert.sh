#!/bin/bash
# =============================================================================
# convert.sh — Add Claude Code Starter Kit to an existing project
# =============================================================================
#
# Usage:
#   ./convert.sh [options]
#
# Options:
#   --tier <starter|builder|scale>    Tier to convert to (default: inferred)
#   --tracker <beads|none>            Tracker to use (default: inferred)
#   --metrics <off|low|medium|high|auto>
#                                     Metrics granularity (default: auto — detect from existing project)
#                                       off  = no metrics
#                                       high = per-bead segments + coordinate-phase tracking (tier 3 + beads only)
#                                       low, medium = reserved for future, not yet implemented
#   --add-extension <name>            Add an extension (currently: metrics — equivalent to --metrics high)
#   --target <path>                   Target project directory (default: cwd)
#   --dry-run                         Emit a plan without launching Claude
#   --dangerous                       Skip Claude Code permission prompts
#   --use-plan <file>                  Pass a previously generated plan to Claude
#
# The shell stages templates into a temp dir, builds a categorized plan, and
# launches Claude with a structured prompt that points at convert.md as the
# operating spec. All intelligent merging (existing files, permissions JSON,
# placeholder filling, migrations) is delegated to Claude.
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

TIER=""
TIER_NAME=""
TRACKER=""
TARGET_DIR="$(pwd)"
DRY_RUN=false
DANGEROUS=false
METRICS_LEVEL="auto"
WITH_METRICS=false
ADD_EXTENSION=""
SOURCE_DOC=""

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

info()  { printf "%b\n" "${CYAN}${BOLD}[info]${NC}  $1"; }
ok()    { printf "%b\n" "${GREEN}${BOLD}[ok]${NC}    $1"; }
warn()  { printf "%b\n" "${YELLOW}${BOLD}[warn]${NC}  $1"; }
fail()  { printf "%b\n" "${RED}${BOLD}[fail]${NC}  $1"; exit 1; }

# Keep content inside <!-- tracker:<keep> --> blocks, drop the others.
strip_tracker_blocks() {
    local file="$1"
    local keep="$2"
    local temp
    temp=$(mktemp)

    awk -v keep="$keep" '
    BEGIN { printing = 1 }
    /^[[:space:]>]*(#[[:space:]]+)?<!-- tracker:[a-z]+ -->/ {
        split($0, parts, ":")
        sub(/ .*/, "", parts[2])
        if (parts[2] == keep) {
            printing = 1
        } else {
            printing = 0
        }
        next
    }
    /^[[:space:]>]*(#[[:space:]]+)?<!-- \/tracker:[a-z]+ -->/ {
        printing = 1
        next
    }
    printing { print }
    ' "$file" > "$temp"

    mv "$temp" "$file"
}

# enabled=true: drop only the marker lines (keep content).
# enabled=false: drop markers AND the content between them.
process_metrics_blocks() {
    local file="$1"
    local enabled="$2"
    local temp
    temp=$(mktemp)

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

# =============================================================================
# Parse arguments
# =============================================================================
while [[ $# -gt 0 ]]; do
    case "$1" in
        --tier)
            case "$2" in
                starter) TIER="1-starter"; TIER_NAME="Starter" ;;
                builder) TIER="2-builder"; TIER_NAME="Builder" ;;
                scale)   TIER="3-scale";   TIER_NAME="Scale" ;;
                *) fail "Invalid tier: $2. Use starter, builder, or scale." ;;
            esac
            shift 2 ;;
        --tracker)
            case "$2" in
                beads) TRACKER="beads" ;;
                none)  TRACKER="none" ;;
                *) fail "Invalid tracker: $2. Use beads or none." ;;
            esac
            shift 2 ;;
        --target)
            TARGET_DIR="$(cd "$2" && pwd)"
            shift 2 ;;
        --dry-run)
            DRY_RUN=true
            shift ;;
        --dangerous)
            DANGEROUS=true
            shift ;;
        --metrics)
            case "$2" in
                off|high|auto)
                    METRICS_LEVEL="$2" ;;
                low|medium)
                    fail "--metrics $2 is reserved for future use and not yet implemented. Use --metrics off, --metrics high, or --metrics auto." ;;
                *)
                    fail "Invalid --metrics value: $2. Use off, low (reserved), medium (reserved), high, or auto." ;;
            esac
            shift 2 ;;
        --add-extension)
            ADD_EXTENSION="$2"
            shift 2 ;;
        --use-plan)
            SOURCE_DOC="$2"
            shift 2 ;;
        -h|--help)
            sed -n '3,22p' "$0" | sed 's/^# \{0,1\}//'
            exit 0 ;;
        *)
            fail "Unknown option: $1. Run with --help for usage." ;;
    esac
done

# =============================================================================
# Prerequisites
# =============================================================================
command -v git >/dev/null 2>&1 || fail "git is not installed."
command -v claude >/dev/null 2>&1 || fail "Claude Code is not installed. Run: curl -fsSL https://claude.ai/install.sh | bash"

# =============================================================================
# Tier detection from existing .claude/ files
# =============================================================================
detect_tier() {
    local dir="$1"
    if [ ! -d "$dir/.claude" ]; then
        echo ""
        return
    fi
    if [ -f "$dir/.claude/architecture.md" ] \
       || [ -f "$dir/.claude/sbom.md" ] \
       || [ -f "$dir/.claude/rules/work-item-templates.md" ] \
       || [ -f "$dir/.claude/rules/bead-templates.md" ]; then
        echo "3-scale"
    elif [ -d "$dir/.claude/rules" ] || [ -f "$dir/.claude/security.md" ] || [ -d "$dir/.claude/agents" ]; then
        echo "2-builder"
    else
        echo "1-starter"
    fi
}

DETECTED_TIER="$(detect_tier "$TARGET_DIR")"

# Tracker detection: .beads/ present → beads, else none.
DETECTED_TRACKER="none"
[ -d "$TARGET_DIR/.beads" ] && DETECTED_TRACKER="beads"

# Metrics detection.
DETECTED_METRICS=false
if [ -f "$TARGET_DIR/.claude/schemas/metrics.schema.json" ]; then
    DETECTED_METRICS=true
elif [ -f "$TARGET_DIR/.claude/hooks/token-tracking.sh" ]; then
    if [ "$(wc -l < "$TARGET_DIR/.claude/hooks/token-tracking.sh")" -gt 100 ]; then
        DETECTED_METRICS=true
    fi
fi

# =============================================================================
# Resolve tier / tracker
# =============================================================================
if [ -z "$TIER" ]; then
    if [ -n "$DETECTED_TIER" ]; then
        case "$DETECTED_TIER" in
            1-starter) TIER="1-starter"; TIER_NAME="Starter" ;;
            2-builder) TIER="2-builder"; TIER_NAME="Builder" ;;
            3-scale)   TIER="3-scale";   TIER_NAME="Scale" ;;
        esac
        info "Detected tier: $TIER_NAME (from existing .claude/ files)"
    else
        fail "No --tier given and no .claude/ found in $TARGET_DIR. Pass --tier starter|builder|scale."
    fi
fi

if [ -z "$TRACKER" ]; then
    if [ "$TIER" = "1-starter" ]; then
        TRACKER="none"
    else
        TRACKER="$DETECTED_TRACKER"
        info "Detected tracker: $TRACKER"
    fi
fi

# =============================================================================
# Resolve metrics level → WITH_METRICS boolean
# auto → detect from existing project; high → enable; off → disable.
# --add-extension metrics is equivalent to --metrics high (it overrides auto/off).
# =============================================================================
if [ -n "$ADD_EXTENSION" ]; then
    case "$ADD_EXTENSION" in
        metrics)
            METRICS_LEVEL="high" ;;
        *)
            fail "Unknown extension: $ADD_EXTENSION. Available: metrics" ;;
    esac
fi

case "$METRICS_LEVEL" in
    auto)
        if [ "$DETECTED_METRICS" = true ]; then
            METRICS_LEVEL="high"
            info "Detected metrics: high (from existing .claude/schemas or token-tracking.sh)"
        else
            METRICS_LEVEL="off"
        fi
        ;;
esac

if [ "$METRICS_LEVEL" = "high" ]; then
    [ "$TIER" = "3-scale" ] || fail "--metrics high requires tier 3 (architecture.md/backend.md/frontend.md split)."
    [ "$TRACKER" = "beads" ] || fail "--metrics high requires --tracker beads. The metrics extension is hardcoded to beads vocabulary (bead_id, --bead). A future Phase 4 vocabulary rename will lift this restriction."
    [ -d "$TARGET_DIR/.beads" ] || fail "--metrics high requires beads (no .beads/ found in $TARGET_DIR)."
    WITH_METRICS=true
fi

# =============================================================================
# Stage templates into a temp dir
# =============================================================================
TEMPLATE_DIR="$REPO_DIR/templates/$TIER"
[ -d "$TEMPLATE_DIR" ] || fail "Template tier not found: $TEMPLATE_DIR"

STAGING_DIR="$(mktemp -d -t convert-staging-XXXXXX)"
trap 'rm -rf "$STAGING_DIR"' EXIT

cp -r "$TEMPLATE_DIR/." "$STAGING_DIR/"

if [ "$WITH_METRICS" = true ] && [ "$TIER" = "3-scale" ]; then
    EXT_DIR="$REPO_DIR/templates/extensions/metrics"
    [ -d "$EXT_DIR" ] || fail "Metrics extension not found at $EXT_DIR"
    cp -r "$EXT_DIR/." "$STAGING_DIR/"
fi

# Strip conditional blocks in staging so the plan reflects what Claude will apply.
TRACKER_KEY="$TRACKER"
WHILE_FIND=$(find "$STAGING_DIR" \( -name "*.md" -o -name "*.yaml" \) -type f)
while IFS= read -r f; do
    [ -f "$f" ] || continue
    if grep -q '<!-- tracker:' "$f" 2>/dev/null; then
        strip_tracker_blocks "$f" "$TRACKER_KEY"
    fi
    if grep -q '<!-- metrics:on -->' "$f" 2>/dev/null; then
        if [ "$WITH_METRICS" = true ]; then
            process_metrics_blocks "$f" "true"
        else
            process_metrics_blocks "$f" "false"
        fi
    fi
done <<< "$WHILE_FIND"

# =============================================================================
# Universal no-merge directories: copy if absent, leave alone if present.
# These never live inside .claude/ and never need merge logic.
# =============================================================================
if [ "$DRY_RUN" = false ]; then
    for dir in .archive .github; do
        if [ -d "$STAGING_DIR/$dir" ] && [ ! -d "$TARGET_DIR/$dir" ]; then
            cp -r "$STAGING_DIR/$dir" "$TARGET_DIR/"
            ok "Copied $dir/ to project root"
        fi
    done
fi

# =============================================================================
# Build plan summary
# =============================================================================
PLAN_ADD=()
PLAN_DIFFER=()
PLAN_MATCH=()
PLAN_EXTRA=()
PLAN_MIGRATIONS=()

# Walk staged .claude/-bound files. Templates live at the top of the tier dir
# (e.g. claude.md, security.md) plus subdirs (commands/, rules/, ...). The
# universal no-merge dirs (.archive, .github) are excluded.
while IFS= read -r src; do
    rel="${src#$STAGING_DIR/}"
    case "$rel" in
        .archive/*|.github/*) continue ;;
    esac
    dest="$TARGET_DIR/.claude/$rel"
    if [ ! -e "$dest" ]; then
        PLAN_ADD+=("$rel")
    elif cmp -s "$src" "$dest"; then
        PLAN_MATCH+=("$rel")
    else
        PLAN_DIFFER+=("$rel")
    fi
done < <(cd "$STAGING_DIR" && find . -type f -not -path './.archive/*' -not -path './.github/*' | sed 's|^\./||')

# EXTRA = files in project's .claude/ that aren't in staging.
if [ -d "$TARGET_DIR/.claude" ]; then
    while IFS= read -r dest; do
        rel="${dest#$TARGET_DIR/.claude/}"
        if [ ! -e "$STAGING_DIR/$rel" ]; then
            PLAN_EXTRA+=("$rel")
        fi
    done < <(find "$TARGET_DIR/.claude" -type f)
fi

# Migration flags for Claude.
if [ -f "$TARGET_DIR/.claude/workflow.md" ] && [ -f "$STAGING_DIR/rules/workflow.md" ]; then
    PLAN_MIGRATIONS+=("migrate-flat-workflow")
fi
if [ -f "$TARGET_DIR/.claude/rules/bead-templates.md" ] && [ -f "$STAGING_DIR/rules/work-item-templates.md" ]; then
    PLAN_MIGRATIONS+=("migrate-bead-templates")
fi
if [ -f "$TARGET_DIR/.claude/rules/workflow.md" ] && [ -f "$STAGING_DIR/rules/workflow.md" ]; then
    PROJ_LINES=$(wc -l < "$TARGET_DIR/.claude/rules/workflow.md")
    TMPL_LINES=$(wc -l < "$STAGING_DIR/rules/workflow.md")
    if [ "$PROJ_LINES" -gt 50 ] && [ "$TMPL_LINES" -lt 30 ]; then
        PLAN_MIGRATIONS+=("migrate-monolith-workflow")
    fi
fi

# =============================================================================
# Format plan summary
# =============================================================================
emit_plan() {
    echo "# Convert Plan"
    echo ""
    echo "Tier:            $TIER_NAME ($TIER)"
    echo "Tracker:         $TRACKER"
    echo "Metrics:         $METRICS_LEVEL"
    echo "Target:          $TARGET_DIR"
    echo "Staging dir:     $STAGING_DIR"
    echo "Detected tier:   ${DETECTED_TIER:-(none)}"
    echo "Detected metrics:$DETECTED_METRICS"
    echo ""
    echo "## add (${#PLAN_ADD[@]})"
    for f in "${PLAN_ADD[@]:-}"; do [ -n "$f" ] && echo "  - $f"; done
    echo ""
    echo "## differ (${#PLAN_DIFFER[@]})"
    for f in "${PLAN_DIFFER[@]:-}"; do [ -n "$f" ] && echo "  - $f"; done
    echo ""
    echo "## match (${#PLAN_MATCH[@]})"
    for f in "${PLAN_MATCH[@]:-}"; do [ -n "$f" ] && echo "  - $f"; done
    echo ""
    echo "## extra (${#PLAN_EXTRA[@]})"
    for f in "${PLAN_EXTRA[@]:-}"; do [ -n "$f" ] && echo "  - $f"; done
    echo ""
    echo "## migrations (${#PLAN_MIGRATIONS[@]})"
    for f in "${PLAN_MIGRATIONS[@]:-}"; do [ -n "$f" ] && echo "  - $f"; done
}

if [ "$DRY_RUN" = true ]; then
    KIT_VERSION=$(git -C "$REPO_DIR" describe --tags --always 2>/dev/null || echo "unknown")
    PLAN_FILE="$TARGET_DIR/convert-plan-${TIER}-$(date +%Y%m%d-%H%M%S).md"
    {
        echo "<!-- Generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ") -->"
        echo "<!-- Kit version: $KIT_VERSION -->"
        echo ""
        emit_plan
    } > "$PLAN_FILE"
    ok "Plan written to $PLAN_FILE"
    echo ""
    emit_plan
    exit 0
fi

# =============================================================================
# Beads quickstart (mechanical, no judgment needed)
# =============================================================================
if [ "$TRACKER" = "beads" ] && [ ! -d "$TARGET_DIR/.beads" ]; then
    if command -v bd >/dev/null 2>&1; then
        info "Initializing beads..."
        (cd "$TARGET_DIR" && bd quickstart 2>/dev/null) || warn "bd quickstart failed — run manually."
    else
        warn "beads (bd) not installed — skipping bd quickstart. Install: npm install -g beads-ts"
    fi
fi

# =============================================================================
# Build Claude prompt
# =============================================================================
PLAN_TEXT="$(emit_plan)"
CONVERT_MD="$SCRIPT_DIR/convert.md"

PROMPT="You are converting an existing project to use the Claude Code Starter Kit ($TIER_NAME tier)."
PROMPT="$PROMPT Operating spec: $CONVERT_MD — read it first, then follow it."
PROMPT="$PROMPT"
PROMPT="$PROMPT Target project: $TARGET_DIR"
PROMPT="$PROMPT Staging dir (already prepared by the shell, conditional blocks already stripped): $STAGING_DIR"
PROMPT="$PROMPT Tier: $TIER_NAME ($TIER). Tracker: $TRACKER. Metrics: $METRICS_LEVEL."
PROMPT="$PROMPT"
PROMPT="$PROMPT Apply files from \$STAGING_DIR into \$TARGET_DIR/.claude/ (NOT from the kit's templates/ directory directly)."
PROMPT="$PROMPT The shell has copied .archive/ and .github/ to the project root if they were absent — you do NOT need to handle those."
PROMPT="$PROMPT Everything inside .claude/ is your responsibility, including settings.local.json permissions merge, hook registration, placeholder filling, and the DIFFER prompt for each existing file that differs."
PROMPT="$PROMPT"
PROMPT="$PROMPT Plan summary follows. Categories: add (file in staging, not in project), differ (in both, content differs), match (in both, identical), extra (in project's .claude/ but not in staging — preserve), migrations (legacy layouts to reconcile)."
PROMPT="$PROMPT"
PROMPT="$PROMPT $PLAN_TEXT"

if [ -n "$SOURCE_DOC" ] && [ -f "$SOURCE_DOC" ]; then
    SOURCE_DOC_ABS="$(cd "$(dirname "$SOURCE_DOC")" && pwd)/$(basename "$SOURCE_DOC")"
    PROMPT="$PROMPT"
    PROMPT="$PROMPT A previously generated plan exists at $SOURCE_DOC_ABS. Read it first; execute it; do not re-ask questions it already answers."
fi

cd "$TARGET_DIR"

CLAUDE_ARGS=()
if [ "$DANGEROUS" = true ]; then
    CLAUDE_ARGS+=("--dangerously-skip-permissions")
    printf "%b\n" "${RED}${BOLD}=== DANGEROUS MODE ===${NC}"
    printf "%b\n" "All permission prompts will be bypassed."
    echo ""
fi

printf "%b\n" "${BOLD}Starting Claude Code in $TARGET_DIR${NC}"
echo ""

CLAUDE_ARGS+=("$PROMPT")
exec claude "${CLAUDE_ARGS[@]}"
