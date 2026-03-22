#!/bin/bash
# =============================================================================
# convert.sh — Add Claude Code Starter Kit to an existing project
# =============================================================================
#
# Usage:
#   ./convert.sh [options]
#
# Options:
#   --tier <starter|builder|scale>    Skip tier selection prompt
#   --tracker <beads|github|none>     Skip tracker selection prompt
#   --target <path>                   Target project directory (default: cwd)
#   --dry-run                         Preview changes without modifying anything
#   --dangerous                       Skip all Claude Code permission prompts
#
# Examples:
#   ./convert.sh                                    # Interactive
#   ./convert.sh --tier builder --tracker beads      # Non-interactive
#   ./convert.sh --target ~/my-project --tier scale  # Specific directory
#   ./convert.sh --dry-run --tier builder             # Preview only
#   ./convert.sh --dangerous --tier builder            # No permission prompts
#
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# Defaults
TIER=""
TIER_NAME=""
TRACKER=""
TARGET_DIR="$(pwd)"
DRY_RUN=false
DANGEROUS=false
SOURCE_DOC=""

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
strip_tracker_blocks() {
    local file="$1"
    local keep="$2"
    local temp
    temp=$(mktemp)

    awk -v keep="$keep" '
    BEGIN { printing = 1 }
    /^<!-- tracker:[a-z]+ -->/ {
        split($0, parts, ":")
        sub(/ .*/, "", parts[2])
        if (parts[2] == keep) {
            printing = 1
        } else {
            printing = 0
        }
        next
    }
    /^<!-- \/tracker:[a-z]+ -->/ {
        printing = 1
        next
    }
    printing { print }
    ' "$file" > "$temp"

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
                beads)  TRACKER="beads" ;;
                github) TRACKER="github-issues" ;;
                none)   TRACKER="none" ;;
                *) fail "Invalid tracker: $2. Use beads, github, or none." ;;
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
        --use-plan)
            SOURCE_DOC="$2"
            shift 2 ;;
        -h|--help)
            head -18 "$0" | tail -15
            exit 0 ;;
        *)
            fail "Unknown option: $1. Run with --help for usage." ;;
    esac
done

# =============================================================================
# Step 1: Check prerequisites
# =============================================================================
info "Checking prerequisites..."

command -v git >/dev/null 2>&1 || fail "git is not installed."
ok "git"

command -v claude >/dev/null 2>&1 || fail "Claude Code is not installed. Run: curl -fsSL https://claude.ai/install.sh | bash"
ok "claude"

echo ""

# =============================================================================
# Step 2: Audit existing setup
# =============================================================================
info "Auditing existing setup in $TARGET_DIR ..."

EXISTING_CLAUDE=false
EXISTING_BEADS=false
EXISTING_FILES=()

if [ -d "$TARGET_DIR/.claude" ]; then
    EXISTING_CLAUDE=true
    while IFS= read -r -d '' f; do
        EXISTING_FILES+=("$(basename "$f")")
    done < <(find "$TARGET_DIR/.claude" -maxdepth 1 -type f -print0 2>/dev/null)
    ok "Found .claude/ with ${#EXISTING_FILES[@]} files: ${EXISTING_FILES[*]}"
else
    warn "No .claude/ directory found — this will be a fresh setup"
fi

if [ -d "$TARGET_DIR/.beads" ]; then
    EXISTING_BEADS=true
    ok "Found .beads/ (beads already initialized)"
fi

echo ""

# =============================================================================
# Step 3: Ask tier (if not provided via args)
# =============================================================================
if [ -z "$TIER" ]; then
    # Try to infer tier from existing setup
    INFERRED=""
    if [ "$EXISTING_CLAUDE" = true ]; then
        if [ -d "$TARGET_DIR/.claude/rules" ] || [ -f "$TARGET_DIR/.claude/security.md" ]; then
            if [ -f "$TARGET_DIR/.claude/sbom.md" ] || [ -f "$TARGET_DIR/.claude/rules/bead-templates.md" ]; then
                INFERRED="Scale"
            else
                INFERRED="Builder"
            fi
        else
            INFERRED="Starter"
        fi
    fi

    printf "%b\n" "${BOLD}What tier fits this project?${NC}"
    if [ -n "$INFERRED" ]; then
        printf "%b\n" "  (Based on existing files, I'd suggest: ${GREEN}$INFERRED${NC})"
    fi
    echo ""
    printf "  1) ${GREEN}Starter${NC}  — Demo, prototype, hackathon.\n"
    printf "  2) ${YELLOW}Builder${NC}  — Real app with users, small team.\n"
    printf "  3) ${RED}Scale${NC}    — Production system, multiple contributors.\n"
    echo ""
    read -p "Choose a tier [1/2/3]: " tier_choice

    case "$tier_choice" in
        1) TIER="1-starter"; TIER_NAME="Starter" ;;
        2) TIER="2-builder"; TIER_NAME="Builder" ;;
        3) TIER="3-scale";   TIER_NAME="Scale" ;;
        *) fail "Invalid choice." ;;
    esac
fi

ok "Selected tier: $TIER_NAME"
echo ""

# =============================================================================
# Step 4: Ask tracker (if not provided and Builder+Scale)
# =============================================================================
if [ -z "$TRACKER" ] && [ "$TIER" != "1-starter" ]; then
    if [ "$EXISTING_BEADS" = true ]; then
        TRACKER="beads"
        ok "Beads already initialized — using beads tracker"
    else
        printf "%b\n" "${BOLD}How do you want to track work?${NC}"
        echo ""
        printf "  1) ${GREEN}Beads${NC}         — Lightweight issue tracker in your repo\n"
        printf "  2) ${YELLOW}GitHub Issues${NC} — Use GitHub's built-in tracker\n"
        printf "  3) ${CYAN}None${NC}          — No formal tracking\n"
        echo ""
        read -p "Choose a tracker [1/2/3]: " tracker_choice

        case "$tracker_choice" in
            1) TRACKER="beads" ;;
            2) TRACKER="github-issues" ;;
            3) TRACKER="none" ;;
            *) fail "Invalid choice." ;;
        esac
    fi
elif [ "$TIER" = "1-starter" ]; then
    TRACKER="none"
fi

ok "Tracker: $TRACKER"
echo ""

# =============================================================================
# Step 5: Check beads dependencies (if needed)
# =============================================================================
if [ "$TRACKER" = "beads" ] && [ "$EXISTING_BEADS" = false ]; then
    BEADS_READY=true

    if ! command -v dolt >/dev/null 2>&1; then
        warn "dolt is not installed (required by beads)"
        echo "  Install: https://docs.dolthub.com/introduction/installation"
        echo ""
        BEADS_READY=false
    fi

    if ! command -v bd >/dev/null 2>&1; then
        warn "beads (bd) is not installed"
        echo "  Install: npm install -g beads-ts"
        echo "  Docs:    https://github.com/steveyegge/beads"
        echo ""
        BEADS_READY=false
    fi

    if [ "$BEADS_READY" = false ]; then
        read -p "Continue without beads? (tracker will be set to none) [Y/n]: " skip_beads
        if [ "$skip_beads" = "n" ] || [ "$skip_beads" = "N" ]; then
            fail "Install the missing dependencies and re-run."
        fi
        TRACKER="none"
        warn "Falling back to no tracker. Install dolt + beads later to enable."
    fi
fi

echo ""

# =============================================================================
# Step 6: Copy templates (or preview in dry-run)
# =============================================================================
TEMPLATE_DIR="$REPO_DIR/templates/$TIER"

# Track what we do
ADDED=()
SKIPPED=()

# Scan for adds vs skips (always, for both dry-run and real)
for f in "$TEMPLATE_DIR"/*.md "$TEMPLATE_DIR"/*.yaml "$TEMPLATE_DIR"/*.json; do
    [ -f "$f" ] || continue
    basename="$(basename "$f")"
    if [ -f "$TARGET_DIR/.claude/$basename" ]; then
        SKIPPED+=("$basename")
    else
        ADDED+=("$basename")
    fi
done

for dir in commands rules skills agents; do
    if [ -d "$TEMPLATE_DIR/$dir" ]; then
        find "$TEMPLATE_DIR/$dir" -type f | while read -r src; do
            rel="${src#$TEMPLATE_DIR/}"
            if [ -f "$TARGET_DIR/.claude/$rel" ]; then
                SKIPPED+=("$rel")
            else
                ADDED+=("$rel")
            fi
        done
    fi
done

for dir in .archive .github; do
    if [ -d "$TEMPLATE_DIR/$dir" ] && [ ! -d "$TARGET_DIR/$dir" ]; then
        ADDED+=("$dir/")
    fi
done

if [ "$DRY_RUN" = true ]; then
    info "[DRY RUN] Would merge $TIER_NAME templates into $TARGET_DIR/.claude/"
    echo ""
    if [ ${#ADDED[@]} -gt 0 ]; then
        echo "  Would add:"
        for f in "${ADDED[@]}"; do echo "    $f"; done
    fi
    if [ ${#SKIPPED[@]} -gt 0 ]; then
        echo "  Would skip (existing — Claude would review):"
        for f in "${SKIPPED[@]}"; do echo "    $f"; done
    fi
    echo ""
    if [ "$TRACKER" = "beads" ] && [ "$EXISTING_BEADS" = false ]; then
        info "[DRY RUN] Would run: bd quickstart"
    elif [ "$TRACKER" != "beads" ] && [ "$TRACKER" != "" ]; then
        info "[DRY RUN] Would adapt workflow.md for $TRACKER tracker"
    fi
else
    info "Merging $TIER_NAME templates into $TARGET_DIR/.claude/ ..."
    mkdir -p "$TARGET_DIR/.claude"

    # Copy template files — skip existing
    for f in "$TEMPLATE_DIR"/*.md "$TEMPLATE_DIR"/*.yaml "$TEMPLATE_DIR"/*.json; do
        [ -f "$f" ] || continue
        basename="$(basename "$f")"
        [ -f "$TARGET_DIR/.claude/$basename" ] && continue
        cp "$f" "$TARGET_DIR/.claude/"
    done

    # Copy subdirectories — merge, don't overwrite
    for dir in commands rules skills agents hooks; do
        if [ -d "$TEMPLATE_DIR/$dir" ]; then
            find "$TEMPLATE_DIR/$dir" -type f | while read -r src; do
                rel="${src#$TEMPLATE_DIR/}"
                dest="$TARGET_DIR/.claude/$rel"
                mkdir -p "$(dirname "$dest")"
                [ -f "$dest" ] && continue
                cp "$src" "$dest"
            done
        fi
    done

    # Root-level directories
    for dir in .archive .github; do
        if [ -d "$TEMPLATE_DIR/$dir" ] && [ ! -d "$TARGET_DIR/$dir" ]; then
            cp -r "$TEMPLATE_DIR/$dir" "$TARGET_DIR/"
        fi
    done

    # Make hooks executable
    if [ -d "$TARGET_DIR/.claude/hooks" ]; then
        chmod +x "$TARGET_DIR/.claude/hooks"/*.sh 2>/dev/null || true
    fi

    echo ""
    [ ${#ADDED[@]} -gt 0 ] && ok "Added ${#ADDED[@]} new files"
    [ ${#SKIPPED[@]} -gt 0 ] && warn "Skipped ${#SKIPPED[@]} existing files (Claude will review)"

    # Set up settings.local.json (permissions + hooks)
    SETTINGS_FILE="$TARGET_DIR/.claude/settings.local.json"

    if [ -f "$TARGET_DIR/.claude/starter-permissions.json" ] && [ ! -f "$SETTINGS_FILE" ]; then
        cp "$TARGET_DIR/.claude/starter-permissions.json" "$SETTINGS_FILE"
        rm "$TARGET_DIR/.claude/starter-permissions.json"
        ok "Permissions installed from starter-permissions.json"
    fi

    if [ -d "$TARGET_DIR/.claude/hooks" ] && command -v jq >/dev/null 2>&1; then
        if [ -f "$SETTINGS_FILE" ]; then
            # Merge hooks into existing settings (only if hooks key doesn't exist)
            if ! jq -e '.hooks' "$SETTINGS_FILE" >/dev/null 2>&1; then
                info "Registering hooks in settings.local.json..."
                HOOKS_JSON='{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/session-start.sh"}]}]}}'
                MERGED=$(jq --argjson hooks "$HOOKS_JSON" '. + $hooks' "$SETTINGS_FILE")
                echo "$MERGED" > "$SETTINGS_FILE"
                ok "Hooks registered"
            else
                warn "Hooks already registered in settings.local.json — skipping"
            fi
        fi
    fi

    # Map tracker flag to marker name
    TRACKER_KEY="beads"
    if [ "$TRACKER" = "github-issues" ]; then
        TRACKER_KEY="github"
    elif [ "$TRACKER" = "none" ]; then
        TRACKER_KEY="none"
    fi

    # Strip tracker-conditional blocks from newly added files only
    # (existing/skipped files are handled by Claude during the merge session)
    if [ ${#ADDED[@]} -gt 0 ]; then
        for rel in "${ADDED[@]}"; do
            f="$TARGET_DIR/.claude/$rel"
            if [ -f "$f" ] && grep -q '<!-- tracker:' "$f" 2>/dev/null; then
                strip_tracker_blocks "$f" "$TRACKER_KEY"
            fi
        done
        ok "New templates adapted for $TRACKER tracker"
    fi

    # Remove beads-only files for non-beads trackers
    if [ "$TRACKER_KEY" != "beads" ]; then
        rm -f "$TARGET_DIR/.claude/rules/bead-templates.md"
    fi

    # Initialize beads if selected
    if [ "$TRACKER" = "beads" ] && [ "$EXISTING_BEADS" = false ]; then
        info "Initializing beads..."
        (cd "$TARGET_DIR" && bd quickstart 2>/dev/null) || warn "bd quickstart failed — run manually"
        ok "Beads initialized"
    fi
fi

echo ""

# =============================================================================
# Step 7: Launch Claude Code to review and fill gaps (or preview)
# =============================================================================
PROMPT="You are converting an existing project to use the Claude Code Starter Kit ($TIER_NAME tier)."
PROMPT="$PROMPT Tracker: $TRACKER."

if [ -n "$SOURCE_DOC" ] && [ -f "$SOURCE_DOC" ]; then
    SOURCE_DOC_ABS="$(cd "$(dirname "$SOURCE_DOC")" && pwd)/$(basename "$SOURCE_DOC")"
    PROMPT="$PROMPT CRITICAL: A plan file exists at $SOURCE_DOC_ABS."
    PROMPT="$PROMPT BEFORE doing anything else, read this file in its entirety."
    PROMPT="$PROMPT It contains a previously generated plan describing what changes to make."
    PROMPT="$PROMPT Execute the plan as described. DO NOT ask questions that are already answered in it."
    PROMPT="$PROMPT Only ask about information NOT covered in the plan."
fi

if [ "$DRY_RUN" = true ]; then
    PROMPT="$PROMPT This is a DRY RUN. Do NOT create, edit, or write any files."
    PROMPT="$PROMPT Do NOT run any commands that modify state (no bd create, no git, no file writes)."
    PROMPT="$PROMPT Instead, describe exactly what you WOULD do:"
    PROMPT="$PROMPT - List each file that would be created or modified"
    PROMPT="$PROMPT - Show what content would change (summarized)"
    PROMPT="$PROMPT - List each command that would be run"
    PROMPT="$PROMPT - Summarize the final project state"
else
    PROMPT="$PROMPT Templates have been copied to .claude/. Some files were skipped because they already exist."
fi

if [ ${#SKIPPED[@]} -gt 0 ]; then
    PROMPT="$PROMPT Existing files that may need merging: ${SKIPPED[*]}."
    if [ "$DRY_RUN" = true ]; then
        PROMPT="$PROMPT Describe how you would handle each existing file (keep, replace, or merge)."
    else
        PROMPT="$PROMPT For each existing file, compare with the template and ask if I want to keep mine, use the template, or merge."
    fi
fi

PROMPT="$PROMPT Scan the project (package.json, README, etc.) and describe how templates would be filled."
PROMPT="$PROMPT Mark anything you can't determine with [TODO: fill in]."
PROMPT="$PROMPT When done, summarize what was set up. Mention /gogogo and /wrapup."

cd "$TARGET_DIR"

CLAUDE_ARGS=()
if [ "$DANGEROUS" = true ]; then
    CLAUDE_ARGS+=("--dangerously-skip-permissions")
fi

if [ "$DRY_RUN" = true ]; then
    DRY_RUN_FILE="./convert-plan-${TIER}-$(date +%Y%m%d-%H%M%S).md"
    printf "%b\n" "${YELLOW}${BOLD}=== DRY RUN ===${NC}"
    printf "%b\n" "Generating plan (non-interactive)..."
    echo ""

    PLAN_OUTPUT=$(echo "$PROMPT" | claude -p --allowedTools "Read,Glob,Grep" "${CLAUDE_ARGS[@]}" 2>&1)
    CLAUDE_EXIT=$?

    if [ $CLAUDE_EXIT -ne 0 ] || echo "$PLAN_OUTPUT" | grep -qi "^Error:"; then
        fail "Claude failed to generate plan. Output:\n\n$PLAN_OUTPUT"
    fi

    {
        KIT_VERSION=$(git -C "$REPO_DIR" describe --tags --always 2>/dev/null || echo "unknown")
        echo "# Convert Plan"
        echo ""
        echo "Generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
        echo "Kit version: $KIT_VERSION"
        echo "Tier: $TIER_NAME"
        echo "Tracker: $TRACKER"
        echo "Target: $TARGET_DIR"
        echo ""
        echo "---"
        echo ""
        echo "$PLAN_OUTPUT"
    } > "$DRY_RUN_FILE"

    DRY_RUN_FILE_ABS="$(cd "$(dirname "$DRY_RUN_FILE")" && pwd)/$(basename "$DRY_RUN_FILE")"
    CONVERT_ABS="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
    TIER_LOWER=$(echo "$TIER_NAME" | tr '[:upper:]' '[:lower:]')

    ok "Plan saved to $DRY_RUN_FILE_ABS"
    echo ""
    printf "%b\n" "Review the plan, then run:"
    printf "%b\n" "  ${GREEN}${CONVERT_ABS} --use-plan ${DRY_RUN_FILE_ABS} --tier ${TIER_LOWER} --tracker ${TRACKER} --target ${TARGET_DIR}${NC}"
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
