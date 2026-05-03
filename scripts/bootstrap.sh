#!/bin/bash
# =============================================================================
# bootstrap.sh — Set up Claude Code Starter Kit for a new project
# =============================================================================
#
# Usage:
#   ./bootstrap.sh [options] [source-document]
#
# Options:
#   --tier <starter|builder|scale>    Skip tier selection prompt
#   --tracker <beads|none>            Skip tracker selection prompt
#   --metrics <off|low|medium|high>   Metrics granularity (default: off)
#                                       off  = no metrics
#                                       high = per-bead segments + coordinate-phase tracking (tier 3 + beads only)
#                                       low, medium = reserved for future, not yet implemented
#   --target <path>                   Target project directory (default: cwd)
#   --dry-run                         Preview changes without modifying anything
#   --dangerous                       Skip all Claude Code permission prompts
#   --use-plan <file>                  Use a plan file (from prd-builder.sh) as source
#
# Examples:
#   ./bootstrap.sh                                          # Interactive
#   ./bootstrap.sh ~/my-plan.md                             # With source doc
#   ./bootstrap.sh --tier builder --tracker beads            # Non-interactive
#   ./bootstrap.sh --tier scale --tracker beads ~/plan.md    # Full args
#   ./bootstrap.sh --tier scale --tracker beads --metrics high  # Tier 3 + metrics extension
#   ./bootstrap.sh --target ~/new-project --tier starter     # Specific dir
#   ./bootstrap.sh --dry-run --tier builder ~/plan.md        # Preview without changes
#   ./bootstrap.sh --dangerous --tier builder ~/plan.md      # No permission prompts
#   ./bootstrap.sh --use-plan my-project-plan.md             # Use saved plan from prd-builder
#
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SOURCE_DOC=""
TIER=""
TIER_NAME=""
TRACKER=""
TARGET_DIR=""
DRY_RUN=false
DANGEROUS=false
METRICS_LEVEL="off"
WITH_METRICS=false

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --tier)
            case "$2" in
                starter) TIER="1-starter"; TIER_NAME="Starter" ;;
                builder) TIER="2-builder"; TIER_NAME="Builder" ;;
                scale)   TIER="3-scale";   TIER_NAME="Scale" ;;
                auto)    TIER="auto";      TIER_NAME="Auto" ;;
                *) echo "Invalid tier: $2. Use starter, builder, scale, or auto."; exit 1 ;;
            esac
            shift 2 ;;
        --tracker)
            case "$2" in
                beads)  TRACKER="beads" ;;
                none)   TRACKER="none" ;;
                *) echo "Invalid tracker: $2. Use beads or none."; exit 1 ;;
            esac
            shift 2 ;;
        --target)
            TARGET_DIR="$2"
            shift 2 ;;
        --dry-run)
            DRY_RUN=true
            shift ;;
        --dangerous)
            DANGEROUS=true
            shift ;;
        --metrics)
            case "$2" in
                off|high)
                    METRICS_LEVEL="$2" ;;
                low|medium)
                    echo "Error: --metrics $2 is reserved for future use and not yet implemented." >&2
                    echo "       Use --metrics off (default) or --metrics high." >&2
                    exit 1 ;;
                *)
                    echo "Invalid --metrics value: $2. Use off, low (reserved), medium (reserved), or high." >&2
                    exit 1 ;;
            esac
            shift 2 ;;
        --use-plan)
            SOURCE_DOC="$2"
            shift 2 ;;
        -h|--help)
            head -20 "$0" | tail -17
            exit 0 ;;
        -*)
            echo "Unknown option: $1. Run with --help for usage."; exit 1 ;;
        *)
            SOURCE_DOC="$1"
            shift ;;
    esac
done

# Colors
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

# Strip tracker-conditional blocks from template files.
# Usage: strip_tracker_blocks <file> <selected_tracker>
# Keeps content inside <!-- tracker:<selected> --> blocks, removes others.
# Tracker values: beads, none
strip_tracker_blocks() {
    local file="$1"
    local keep="$2"
    local temp
    temp=$(mktemp)

    awk -v keep="$keep" '
    BEGIN { printing = 1 }
    /^[[:space:]>]*(#[[:space:]]+)?<!-- tracker:[a-z]+ -->/ {
        # Extract tracker name: split "<!-- tracker:beads -->" on ":"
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

# Process metrics-conditional blocks from template files.
# Usage: process_metrics_blocks <file> <enabled>
# enabled = "true": remove just the marker lines, preserve content
# enabled = "false": remove markers AND content between them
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
# Step 1: Check prerequisites
# =============================================================================
info "Checking prerequisites..."

command -v git >/dev/null 2>&1 || fail "git is not installed. Install it first."
ok "git"

command -v claude >/dev/null 2>&1 || fail "Claude Code is not installed. Run: curl -fsSL https://claude.ai/install.sh | bash"
ok "claude"

# Node is needed for beads but we'll check later if they choose it
if command -v node >/dev/null 2>&1; then
    ok "node $(node --version)"
else
    warn "node not found — needed if you choose Beads for tracking"
fi

echo ""

# =============================================================================
# Step 2: Ask tier (skip if provided via --tier, or auto-detect from source)
# =============================================================================
if [ "$TIER" = "auto" ] || { [ -z "$TIER" ] && [ -n "$SOURCE_DOC" ]; }; then
    # Have a source doc but no tier — let Claude decide
    TIER="auto"
    TIER_NAME="Auto"
    info "Tier will be recommended by Claude based on the source document."
    echo ""
elif [ -z "$TIER" ]; then
    printf "${BOLD}What are you building?${NC}\n"
    echo ""
    printf "  1) ${GREEN}Starter${NC}  — Demo, prototype, hackathon. Just you, lives days to weeks.\n"
    printf "                   4 templates, 7 commands. No issue tracking.\n"
    echo ""
    printf "  2) ${YELLOW}Builder${NC}  — Real app with users. Small team, lives weeks to months.\n"
    printf "                   8 templates, 2 rules, 8 commands, 3 skills, 9 agents.\n"
    echo ""
    printf "  3) ${RED}Scale${NC}    — Production system. Multiple contributors, months to years.\n"
    printf "                   11 templates, 3 rules, 8 commands, 3 skills, 9 agents.\n"
    echo ""
    printf "  4) ${CYAN}Auto${NC}     — Let Claude recommend based on your source document.\n"
    echo ""
    read -p "Choose a tier [1/2/3/4]: " tier_choice

    case "$tier_choice" in
        1) TIER="1-starter"; TIER_NAME="Starter" ;;
        2) TIER="2-builder"; TIER_NAME="Builder" ;;
        3) TIER="3-scale";   TIER_NAME="Scale" ;;
        4) TIER="auto";      TIER_NAME="Auto" ;;
        *) fail "Invalid choice. Run again and pick 1, 2, 3, or 4." ;;
    esac
fi

ok "Selected tier: $TIER_NAME"
echo ""

# =============================================================================
# Step 3: Ask tracker (skip if provided via --tracker, or Starter)
# =============================================================================
if [ -z "$TRACKER" ]; then
    if [ "$TIER" = "1-starter" ]; then
        TRACKER="none"
    else
        printf "${BOLD}How do you want to track work?${NC}\n"
        echo ""
        printf "  1) ${GREEN}Beads${NC}         — Lightweight issue tracker in your repo (requires dolt + node)\n"
        printf "  2) ${CYAN}None${NC}          — No formal tracking (just git commits + handoff.yaml)\n"
        echo ""
        read -p "Choose a tracker [1/2]: " tracker_choice

        case "$tracker_choice" in
            1) TRACKER="beads" ;;
            2) TRACKER="none" ;;
            *) fail "Invalid choice." ;;
        esac
    fi
fi

ok "Tracker: $TRACKER"
echo ""

# =============================================================================
# Step 3b: Resolve metrics level → WITH_METRICS boolean
# No prompt. Omitting --metrics defaults to off. high requires tier 3 + beads.
# =============================================================================
if [ "$METRICS_LEVEL" = "high" ]; then
    if [ "$TIER" != "3-scale" ]; then
        fail "--metrics high requires --tier scale (the high level layers the metrics extension on tier 3)."
    fi
    if [ "$TRACKER" = "none" ]; then
        fail "--metrics high requires --tracker beads. The metrics extension is hardcoded to beads vocabulary (bead_id, --bead). A future Phase 4 vocabulary rename will lift this restriction."
    fi
    WITH_METRICS=true
fi

ok "Metrics: $METRICS_LEVEL"
echo ""

# =============================================================================
# Step 4: If Beads, check dolt + beads
# =============================================================================
if [ "$TRACKER" = "beads" ]; then
    info "Checking beads dependencies..."
    BEADS_READY=true

    if ! command -v dolt >/dev/null 2>&1; then
        warn "dolt is not installed (required by beads)."
        echo ""
        echo "  Install dolt for your platform:"
        echo "    https://docs.dolthub.com/introduction/installation"
        echo ""
        BEADS_READY=false
    else
        ok "dolt $(dolt version 2>/dev/null | head -1)"
    fi

    if ! command -v bd >/dev/null 2>&1; then
        warn "beads (bd) is not installed."
        echo ""
        echo "  Install beads:"
        echo "    npm install -g beads-ts"
        echo "    https://github.com/steveyegge/beads"
        echo ""
        BEADS_READY=false
    else
        ok "beads (bd)"
    fi

    if [ "$BEADS_READY" = false ]; then
        echo ""
        read -p "Continue without beads? (tracker will be set to none) [Y/n]: " skip_beads
        if [ "$skip_beads" = "n" ] || [ "$skip_beads" = "N" ]; then
            fail "Install the missing dependencies and re-run."
        fi
        TRACKER="none"
        warn "Falling back to no tracker. Install dolt + beads later to enable."
    fi
    echo ""
fi

# =============================================================================
# Step 5: Confirm target directory
# =============================================================================
if [ -z "$TARGET_DIR" ]; then
    TARGET_DIR="$(pwd)"
    printf "%b\n" "${BOLD}Target project directory:${NC} $TARGET_DIR"
    read -p "Is this correct? [Y/n]: " confirm_dir
    if [ "$confirm_dir" = "n" ] || [ "$confirm_dir" = "N" ]; then
        read -p "Enter the project directory path: " TARGET_DIR
    fi
fi
TARGET_DIR="$(cd "$TARGET_DIR" && pwd)"

if [ "$TARGET_DIR" = "$REPO_DIR" ]; then
    fail "Cannot bootstrap into the starter kit repo itself. Run from your project directory."
fi

echo ""

# =============================================================================
# Step 6: Copy templates (or preview in dry-run)
# =============================================================================
if [ "$TIER" = "auto" ]; then
    # Auto mode: skip copy, Claude will decide tier and we'll copy after
    info "Auto mode: Claude will recommend a tier based on the source document."
    info "Templates will be copied after tier is confirmed."
    echo ""
    # Set TEMPLATE_DIR to empty so downstream knows we haven't copied yet
    TEMPLATE_DIR=""
else
    TEMPLATE_DIR="$REPO_DIR/templates/$TIER"
fi

if [ "$TIER" = "auto" ]; then
    # Skip copy — Claude will handle it
    :
elif [ "$DRY_RUN" = true ]; then
    info "[DRY RUN] Would copy $TIER_NAME templates to $TARGET_DIR/.claude/"
    echo ""
    echo "  Files to .claude/:"
    for f in "$TEMPLATE_DIR"/*.md "$TEMPLATE_DIR"/*.yaml "$TEMPLATE_DIR"/*.json; do
        [ -f "$f" ] || continue
        echo "    $(basename "$f")"
    done
    for dir in commands rules skills agents hooks; do
        if [ -d "$TEMPLATE_DIR/$dir" ]; then
            echo "    $dir/ ($(find "$TEMPLATE_DIR/$dir" -type f | wc -l | tr -d ' ') files)"
        fi
    done
    echo ""
    echo "  Files to project root:"
    for dir in .archive .github; do
        [ -d "$TEMPLATE_DIR/$dir" ] && echo "    $dir/"
    done
    echo ""
    if [ "$TRACKER" = "beads" ]; then
        info "[DRY RUN] Would run: bd quickstart"
    elif [ "$TRACKER" != "none" ]; then
        info "[DRY RUN] Would adapt workflow.md for $TRACKER tracker"
    fi
else
    info "Copying $TIER_NAME templates to $TARGET_DIR/.claude/ ..."

    # Create .claude/ structure
    mkdir -p "$TARGET_DIR/.claude"

    # Copy template files (not directories) to .claude/
    for f in "$TEMPLATE_DIR"/*.md "$TEMPLATE_DIR"/*.yaml "$TEMPLATE_DIR"/*.json; do
        [ -f "$f" ] || continue
        cp "$f" "$TARGET_DIR/.claude/"
    done

    # Copy subdirectories to .claude/
    for dir in commands rules skills agents hooks; do
        if [ -d "$TEMPLATE_DIR/$dir" ]; then
            cp -r "$TEMPLATE_DIR/$dir" "$TARGET_DIR/.claude/"
        fi
    done

    # Make hooks executable
    if [ -d "$TARGET_DIR/.claude/hooks" ]; then
        chmod +x "$TARGET_DIR/.claude/hooks"/*.sh 2>/dev/null || true
    fi

    # Copy root-level directories (.archive, .github) to project root
    for dir in .archive .github; do
        if [ -d "$TEMPLATE_DIR/$dir" ]; then
            cp -r "$TEMPLATE_DIR/$dir" "$TARGET_DIR/"
        fi
    done

    ok "Templates copied"

    # =========================================================================
    # Step 6b: Set up settings.local.json (permissions + hooks)
    # =========================================================================
    SETTINGS_FILE="$TARGET_DIR/.claude/settings.local.json"

    if [ -f "$TARGET_DIR/.claude/starter-permissions.json" ] && [ ! -f "$SETTINGS_FILE" ]; then
        # Use starter-permissions as the base settings, then remove the seed file
        cp "$TARGET_DIR/.claude/starter-permissions.json" "$SETTINGS_FILE"
        rm "$TARGET_DIR/.claude/starter-permissions.json"
        ok "Permissions installed from starter-permissions.json"
    elif [ ! -f "$SETTINGS_FILE" ]; then
        # Create minimal settings
        echo '{"permissions":{"allow":[],"deny":[],"ask":[]}}' | jq '.' > "$SETTINGS_FILE"
    fi

    # Register hooks if hooks/ directory exists and jq is available
    if [ -d "$TARGET_DIR/.claude/hooks" ] && command -v jq >/dev/null 2>&1; then
        info "Registering hooks in settings.local.json..."
        HOOKS_JSON=$(jq -n '{
          "hooks": {
            "SessionStart": [{
              "hooks": [{
                "type": "command",
                "command": "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/session-start.sh"
              }]
            }]
          }
        }')
        # Merge hooks into existing settings
        MERGED=$(jq --argjson hooks "$HOOKS_JSON" '. + $hooks' "$SETTINGS_FILE")
        echo "$MERGED" > "$SETTINGS_FILE"
        ok "Hooks registered"
    fi

    # =========================================================================
    # Step 7: Handle tracker choice
    # =========================================================================
    # Map tracker flag to marker name
    TRACKER_KEY="beads"
    if [ "$TRACKER" = "none" ]; then
        TRACKER_KEY="none"
    fi

    # Strip tracker-conditional blocks from all template files
    info "Adapting templates for $TRACKER tracker..."
    find "$TARGET_DIR/.claude" -name "*.md" -o -name "*.yaml" | while read -r f; do
        if grep -q '<!-- tracker:' "$f" 2>/dev/null; then
            strip_tracker_blocks "$f" "$TRACKER_KEY"
        fi
    done
    ok "Templates adapted for $TRACKER"

    # Process metrics-conditional blocks (preserve content if enabled, strip if disabled)
    info "Processing metrics-conditional blocks (enabled=$WITH_METRICS)..."
    find "$TARGET_DIR/.claude" -name "*.md" -o -name "*.yaml" | while read -r f; do
        if grep -q '<!-- metrics:on -->' "$f" 2>/dev/null; then
            process_metrics_blocks "$f" "$WITH_METRICS"
        fi
    done
    ok "Metrics blocks processed"

    # Layer metrics extension files over tier 3 (only if enabled and tier 3)
    if [ "$WITH_METRICS" = true ] && [ "$TIER" = "3-scale" ]; then
        info "Layering metrics extension files..."
        EXT_DIR="$REPO_DIR/templates/extensions/metrics"
        if [ -f "$EXT_DIR/hooks/token-tracking.sh" ]; then
            cp "$EXT_DIR/hooks/token-tracking.sh" "$TARGET_DIR/.claude/hooks/token-tracking.sh"
            chmod +x "$TARGET_DIR/.claude/hooks/token-tracking.sh"
        fi
        if [ -f "$EXT_DIR/schemas/metrics.schema.json" ]; then
            mkdir -p "$TARGET_DIR/.claude/schemas"
            cp "$EXT_DIR/schemas/metrics.schema.json" "$TARGET_DIR/.claude/schemas/"
        fi
        ok "Metrics extension installed"
    fi

    # Note: rules/work-item-templates.md is now tracker-agnostic via conditional blocks
    # — it is NOT deleted for non-beads trackers. The conditional blocks already
    # adapted its content during the strip_tracker_blocks pass above.

    # Initialize beads if selected
    if [ "$TRACKER" = "beads" ]; then
        if [ ! -d "$TARGET_DIR/.beads" ]; then
            info "Initializing beads..."
            (cd "$TARGET_DIR" && bd quickstart 2>/dev/null) || warn "bd quickstart failed — you may need to run it manually"
            ok "Beads initialized"
        else
            ok "Beads already initialized (.beads/ exists)"
        fi
    fi
fi

echo ""

# =============================================================================
# Step 8: Launch Claude Code to populate templates (or preview)
# =============================================================================

# Build the prompt based on choices
# Resolve source doc to absolute path if provided
SOURCE_DOC_ABS=""
if [ -n "$SOURCE_DOC" ] && [ -f "$SOURCE_DOC" ]; then
    SOURCE_DOC_ABS="$(cd "$(dirname "$SOURCE_DOC")" && pwd)/$(basename "$SOURCE_DOC")"
fi

# Build the prompt
if [ "$TIER" = "auto" ]; then
    PROMPT="You are setting up a Claude Code project. The tier has NOT been chosen yet."
    PROMPT="$PROMPT The template tiers are available at $REPO_DIR/templates/ (1-starter, 2-builder, 3-scale)."
    PROMPT="$PROMPT"
    PROMPT="$PROMPT Your first task: read the source document, then RECOMMEND a tier based on these signals:"
    PROMPT="$PROMPT - Starter: solo dev, prototype, days to weeks, no auth, simple architecture"
    PROMPT="$PROMPT - Builder: real app with users, small team, weeks to months, has auth/security needs"
    PROMPT="$PROMPT - Scale: production system, multiple contributors, months to years, full-stack, compliance matters"
    if [ "$DRY_RUN" = true ]; then
        PROMPT="$PROMPT"
        PROMPT="$PROMPT Since this is a dry run, recommend a tier AND produce the full plan in one pass."
        PROMPT="$PROMPT Do NOT wait for confirmation. Assume your recommendation is accepted."
        PROMPT="$PROMPT Show: 1) Your tier recommendation with justification, 2) Template content plans for that tier, 3) Bead decomposition."
        PROMPT="$PROMPT IMPORTANT: On the very first line of your response, output exactly: RECOMMENDED_TIER: starter, RECOMMENDED_TIER: builder, or RECOMMENDED_TIER: scale"
    else
        PROMPT="$PROMPT"
        PROMPT="$PROMPT After recommending a tier, WAIT for my confirmation before proceeding."
        PROMPT="$PROMPT Once confirmed, copy the tier templates from $REPO_DIR/templates/<tier>/ to $TARGET_DIR/.claude/"
        PROMPT="$PROMPT Then fill them in from the source document."
        PROMPT="$PROMPT Copy .archive/ and .github/ to $TARGET_DIR/ (project root, not inside .claude/)."
    fi
else
    # Known tier — templates already copied
    TEMPLATE_FILES=""
    if [ "$TIER" = "3-scale" ]; then
        TEMPLATE_FILES="architecture.md, backend.md, frontend.md, data-model.md, security.md, tests.md"
    elif [ "$TIER" = "2-builder" ]; then
        TEMPLATE_FILES="prd.md, infra.md, security.md, tests.md"
    else
        TEMPLATE_FILES="prd.md, infra.md"
    fi

    PROMPT="You are populating Claude Code context templates for a $TIER_NAME tier project."
    PROMPT="$PROMPT Tracker: $TRACKER."
    PROMPT="$PROMPT"
    PROMPT="$PROMPT IMPORTANT CONTEXT: The template files have ALREADY been copied to .claude/."
    PROMPT="$PROMPT The following files exist in .claude/ and contain placeholder content: $TEMPLATE_FILES."
fi

PROMPT="$PROMPT"
PROMPT="$PROMPT Your job is to fill in the template files with project-specific content."
PROMPT="$PROMPT Do NOT create new files outside .claude/. Do NOT scaffold application code."
PROMPT="$PROMPT Do NOT create CLAUDE.md, backend/CLAUDE.md, or any files outside .claude/."
PROMPT="$PROMPT"
PROMPT="$PROMPT If a template file does not apply to this project (e.g., frontend.md for a backend-only app),"
PROMPT="$PROMPT delete it rather than leaving it empty. Only keep templates that are relevant."

if [ "$DRY_RUN" = true ]; then
    PROMPT="$PROMPT"
    PROMPT="$PROMPT This is a DRY RUN. Do NOT write any files or run any commands."
    PROMPT="$PROMPT Instead, for each template file in .claude/, describe:"
    PROMPT="$PROMPT - What content you would write to it (summarized, key sections only)"
    PROMPT="$PROMPT - What information you extracted from the source document for it"
    PROMPT="$PROMPT - What is still [TODO] because the source doesn't cover it"
    if [ "$TRACKER" = "beads" ]; then
        PROMPT="$PROMPT Also list the bd create commands you would run, with titles, types, and phases."
    fi
fi

if [ -n "$SOURCE_DOC_ABS" ]; then
    PROMPT="$PROMPT"
    PROMPT="$PROMPT CRITICAL: Read the source document at $SOURCE_DOC_ABS FIRST, before doing anything else."
    PROMPT="$PROMPT This file contains the product definition, features, and/or implementation plan."
    PROMPT="$PROMPT Extract ALL information from it to populate the templates."
    PROMPT="$PROMPT DO NOT ask questions that are answered in this document."
    PROMPT="$PROMPT Only ask about information that is genuinely missing from the source."
    PROMPT="$PROMPT"
    PROMPT="$PROMPT If the source document lives in a directory with sibling docs (e.g. research.md,"
    PROMPT="$PROMPT lessons_learned/, lexicon.prd.md), READ THOSE TOO. The named source is often"
    PROMPT="$PROMPT one entry point into a larger spec. When sibling docs DISAGREE with the named"
    PROMPT="$PROMPT source, do not silently pick one — surface the contradiction explicitly and,"
    PROMPT="$PROMPT if beads are enabled, create a decision-type bead to resolve it (see step 5"
    PROMPT="$PROMPT below) and block any downstream work the resolution would reshape."
    PROMPT="$PROMPT"
    if [ "$TIER" = "3-scale" ]; then
        PROMPT="$PROMPT Map source content to Scale templates:"
        PROMPT="$PROMPT - architecture.md → Product Guidance (vision, personas, exclusions), tech stack, system diagram, how to run, technology decisions table"
        PROMPT="$PROMPT - backend.md → API routes, service patterns, endpoints (if in source)"
        PROMPT="$PROMPT - frontend.md → Pages, components, UI patterns (if in source)"
        PROMPT="$PROMPT - data-model.md → Database schema, entities, relationships (if in source)"
        PROMPT="$PROMPT - security.md → Auth method, data sensitivity, secrets"
        PROMPT="$PROMPT - tests.md → Testing strategy, frameworks, key scenarios"
    else
        PROMPT="$PROMPT Map source content to templates:"
        PROMPT="$PROMPT - prd.md → Project name, summary, users, features as user stories, exclusions, look and feel"
        PROMPT="$PROMPT - infra.md → Language, framework, architecture, how to run, data storage, deployment"
        PROMPT="$PROMPT - security.md → Auth, data sensitivity, secrets"
    fi
else
    PROMPT="$PROMPT"
    PROMPT="$PROMPT No source document provided. Walk me through filling in the templates interactively."
    if [ "$TIER" = "3-scale" ]; then
        PROMPT="$PROMPT Start with architecture.md (what am I building + how?), then security.md."
    else
        PROMPT="$PROMPT Start with prd.md (what am I building?), then infra.md (how?)."
    fi
fi

PROMPT="$PROMPT"
PROMPT="$PROMPT Mark anything you cannot determine with [TODO: fill in]."

if [ "$TRACKER" = "beads" ]; then
    PROMPT="$PROMPT"
    PROMPT="$PROMPT BEADS CREATION — After filling templates, decompose the project into beads following this structure:"
    PROMPT="$PROMPT"
    PROMPT="$PROMPT 1. Identify natural phases from the source (e.g., Phase 1: Core/Infrastructure, Phase 2: Features, Phase 3: Polish)."
    PROMPT="$PROMPT 2. Create an EPIC for each phase: bd create 'Phase 1: <name>' --type epic"
    PROMPT="$PROMPT 3. Create CHILD BEADS under each epic: bd create '<feature title>' --type feature --parent <epic-id>"
    PROMPT="$PROMPT 4. Use the correct type: feature (user-facing), chore (infra/config/tests), bug (defects)."
    PROMPT="$PROMPT    Use --type decision for items that produce findings (spikes, architectural"
    PROMPT="$PROMPT    questions, source-document contradictions) — these typically BLOCK the items"
    PROMPT="$PROMPT    their findings will reshape."
    PROMPT="$PROMPT 5. Wire dependencies. Granularity matters more than most agents assume:"
    PROMPT="$PROMPT       bd dep add <later-id> <earlier-id> -t blocks"
    PROMPT="$PROMPT    - Epic-to-epic deps gate whole phases (cws-epic blocks 0to-epic blocks rk8-epic)."
    PROMPT="$PROMPT      Necessary but not sufficient — children of the gated epic surface together"
    PROMPT="$PROMPT      when the upstream epic closes, even ones that need a specific sibling."
    PROMPT="$PROMPT    - Child-to-child cross-phase deps enable parallel start (a Phase 3 forecast bead"
    PROMPT="$PROMPT      that needs only the cold/warm + warmup outputs from Phase 2 should block on"
    PROMPT="$PROMPT      THOSE specific Phase 2 children, not the whole Phase 2 epic)."
    PROMPT="$PROMPT    - Within-phase child-to-child deps are REQUIRED whenever one sibling needs"
    PROMPT="$PROMPT      another's output. Without them, bd ready surfaces both as ready simultaneously."
    PROMPT="$PROMPT    Audit rule (from rules/work-item-templates.md Readiness Checklist):"
    PROMPT="$PROMPT    Every 'depends on' / 'blocks on' / 'after X' / 'requires X' / 'prerequisite'"
    PROMPT="$PROMPT    claim you write in a bead description MUST have a matching bd dep add entry."
    PROMPT="$PROMPT    Prose without a graph entry is a defect. After creating beads, grep each"
    PROMPT="$PROMPT    description for those words and confirm a formal dep entry exists for each match,"
    PROMPT="$PROMPT    OR reword the prose as informational ('works alongside X', not 'depends on X')."
    if [ "$TIER" = "3-scale" ]; then
        PROMPT="$PROMPT 6. For Scale tier, use the STUB TEMPLATE from rules/work-item-templates.md for each bead:"
        PROMPT="$PROMPT    - Summary: one sentence (what + why)"
        PROMPT="$PROMPT    - Persona: End User | Developer | System"
        PROMPT="$PROMPT    - Phase: which epic this belongs to"
        PROMPT="$PROMPT    - Open Questions: what needs deciding before full spec"
        PROMPT="$PROMPT    - Rough Size: S/M/L with one-line rationale"
        PROMPT="$PROMPT 7. Set triage state by phase:"
        PROMPT="$PROMPT    - Phase 1 beads: bd set-state <id> triage=triaged"
        PROMPT="$PROMPT    - Phase 2+ beads: bd set-state <id> triage=backlog"
    else
        PROMPT="$PROMPT 6. Phase 1 beads are ready to work. Later phases are backlog."
    fi
    PROMPT="$PROMPT"
    PROMPT="$PROMPT 8. VERIFY before declaring done. Do not skip this step:"
    PROMPT="$PROMPT    - bd ready              — confirm only truly-startable items are returned."
    PROMPT="$PROMPT                              No bead whose prose says 'depends on X' should appear"
    PROMPT="$PROMPT                              while X is still open."
    PROMPT="$PROMPT    - bd dep tree <epic-id> — for each epic, confirm the visual tree matches"
    PROMPT="$PROMPT                              the prose 'Depends on:' lines in child descriptions."
    PROMPT="$PROMPT    - bd lint               — surfaces structural template gaps."
    PROMPT="$PROMPT"
    PROMPT="$PROMPT Do NOT create a flat list of unrelated beads. Every bead must belong to an epic."
    if [ "$DRY_RUN" = true ]; then
        PROMPT="$PROMPT Since this is a dry run, LIST the bd commands you would run (do not execute them)."
        PROMPT="$PROMPT Show them as a hierarchical tree: Epic → child beads with types and phases."
    fi
fi

PROMPT="$PROMPT When done, summarize what was set up. Mention /gogogo to start a session and /wrapup to end one."

# Launch Claude Code
cd "$TARGET_DIR"

CLAUDE_ARGS=()
if [ "$DANGEROUS" = true ]; then
    CLAUDE_ARGS+=("--dangerously-skip-permissions")
fi

if [ "$DRY_RUN" = true ]; then
    # Dry run: use print mode, save plan to file for later --use-plan
    printf "%b\n" "${YELLOW}${BOLD}=== DRY RUN ===${NC}"
    printf "%b\n" "Generating plan (non-interactive)..."
    echo ""

    PLAN_OUTPUT=$(echo "$PROMPT" | claude -p --allowedTools "Read,Glob,Grep" "${CLAUDE_ARGS[@]}" 2>&1)
    CLAUDE_EXIT=$?

    if [ $CLAUDE_EXIT -ne 0 ] || echo "$PLAN_OUTPUT" | grep -qi "^Error:"; then
        fail "Claude failed to generate plan. Output:\n\n$PLAN_OUTPUT"
    fi

    # For auto tier, parse the recommended tier from Claude's output
    PLAN_TIER="$TIER"
    PLAN_TIER_NAME="$TIER_NAME"
    if [ "$TIER" = "auto" ]; then
        RECOMMENDED=$(echo "$PLAN_OUTPUT" | grep -oi 'RECOMMENDED_TIER: *[a-z]*' | head -1 | sed 's/.*: *//' | tr '[:upper:]' '[:lower:]')
        case "$RECOMMENDED" in
            scale)   PLAN_TIER="3-scale";   PLAN_TIER_NAME="Scale" ;;
            builder) PLAN_TIER="2-builder"; PLAN_TIER_NAME="Builder" ;;
            starter) PLAN_TIER="1-starter"; PLAN_TIER_NAME="Starter" ;;
            *)       warn "Could not parse recommended tier from output; using 'auto'" ;;
        esac
    fi

    DRY_RUN_FILE="./bootstrap-plan-${PLAN_TIER}-$(date +%Y%m%d-%H%M%S).md"

    {
        KIT_VERSION=$(git -C "$REPO_DIR" describe --tags --always 2>/dev/null || echo "unknown")
        echo "# Bootstrap Plan"
        echo ""
        echo "Generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
        echo "Kit version: $KIT_VERSION"
        echo "Tier: $PLAN_TIER_NAME"
        echo "Tracker: $TRACKER"
        echo "Target: $TARGET_DIR"
        if [ -n "$SOURCE_DOC" ]; then
            echo "Source: $SOURCE_DOC"
        fi
        echo ""
        echo "---"
        echo ""
        echo "$PLAN_OUTPUT"
    } > "$DRY_RUN_FILE"

    DRY_RUN_FILE_ABS="$(cd "$(dirname "$DRY_RUN_FILE")" && pwd)/$(basename "$DRY_RUN_FILE")"
    BOOTSTRAP_ABS="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
    TIER_LOWER=$(echo "$PLAN_TIER_NAME" | tr '[:upper:]' '[:lower:]')

    ok "Plan saved to $DRY_RUN_FILE_ABS"
    echo ""
    printf "%b\n" "Review the plan, then run:"
    printf "%b\n" "  ${GREEN}${BOOTSTRAP_ABS} --use-plan ${DRY_RUN_FILE_ABS} --tier ${TIER_LOWER} --tracker ${TRACKER} --target ${TARGET_DIR}${NC}"
    echo ""
else
    if [ "$DANGEROUS" = true ]; then
        printf "%b\n" "${RED}${BOLD}=== DANGEROUS MODE ===${NC}"
        printf "%b\n" "All permission prompts will be bypassed. Claude Code can run any tool without asking."
        echo ""
    fi
    printf "%b\n" "${BOLD}Starting Claude Code in $TARGET_DIR${NC}"
    echo ""

    claude "${CLAUDE_ARGS[@]}" "$PROMPT"
fi
