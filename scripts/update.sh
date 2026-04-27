#!/bin/bash
# =============================================================================
# update.sh — Update kit files via LLM-assisted merge
# =============================================================================
#
# Usage:
#   ./update.sh --dry-run                                         # Generate plan
#   ./update.sh --use-plan plan.md --detail a3f2c1                # Explain change
#   ./update.sh --use-plan plan.md --detail a3f2c1,18c6bf07       # Explain multiple
#   ./update.sh --use-plan plan.md --interactive                  # Review each change
#   ./update.sh --use-plan plan.md --apply 7d6e07cc,9e367bc8      # Apply specific
#   ./update.sh --use-plan plan.md --exclude ec47e87f             # Apply all except
#   ./update.sh --use-plan plan.md                                # Apply all approved/pending
#   ./update.sh                                                   # Detect + apply directly
#   ./update.sh --help                                            # Show this help
#
# See UPDATE_REQUIREMENTS.md for full specification.
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# --- Defaults ----------------------------------------------------------------
TIER="" ; TIER_NAME=""
TRACKER="" ; TRACKER_KEY=""
TARGET_DIR="$(pwd)"
DRY_RUN=false
DANGEROUS=false
DETAIL_HASHES=""
APPLY_HASHES=""
EXCLUDE_HASHES=""
USE_PLAN=""
INTERACTIVE=false

# --- Colors ------------------------------------------------------------------
RED='\033[0;31m' ; GREEN='\033[0;32m' ; YELLOW='\033[1;33m'
CYAN='\033[0;36m' ; BOLD='\033[1m' ; DIM='\033[2m' ; NC='\033[0m'

info()  { printf "%b\n" "${CYAN}${BOLD}[info]${NC}  $1"; }
ok()    { printf "%b\n" "${GREEN}${BOLD}[ok]${NC}    $1"; }
warn()  { printf "%b\n" "${YELLOW}${BOLD}[warn]${NC}  $1"; }
fail()  { printf "%b\n" "${RED}${BOLD}[fail]${NC}  $1"; exit 1; }

# --- Utilities ---------------------------------------------------------------

# Render markdown if a renderer is available, otherwise cat
render_md() {
    if command -v glow >/dev/null 2>&1; then
        glow -s dark -w 80
    elif command -v bat >/dev/null 2>&1; then
        bat --style=plain --language=markdown --paging=never
    elif command -v mdcat >/dev/null 2>&1; then
        mdcat
    else
        cat
    fi
}

file_hash() { printf '%s' "$1" | cksum | awk '{printf "%07x", $1}'; }

strip_tracker_blocks() {
    local file="$1" keep="$2"
    local temp; temp=$(mktemp)
    awk -v keep="$keep" '
    BEGIN { p = 1 }
    /^<!-- tracker:[a-z]+ -->/ {
        split($0, a, ":"); sub(/ .*/, "", a[2])
        p = (a[2] == keep); next
    }
    /^<!-- \/tracker:[a-z]+ -->/ { p = 1; next }
    p { print }
    ' "$file" > "$temp"
    mv "$temp" "$file"
}

# Build an awk-compatible alternation pattern from comma-separated hashes
build_hash_pattern() {
    local hashes="$1" pattern=""
    IFS=',' read -ra list <<< "$hashes"
    for h in "${list[@]}"; do
        h=$(echo "$h" | tr -d ' ')
        pattern="${pattern:+$pattern\\|}\`$h\`"
    done
    echo "$pattern"
}

# Filter a plan file's manifest table, keeping or removing matching rows
filter_plan() {
    local plan="$1" pattern="$2" mode="$3"  # mode: keep|remove
    local temp; temp=$(mktemp)
    if [ "$mode" = "keep" ]; then
        awk -v p="$pattern" '/^\| `[0-9a-f]/ { if ($0 ~ p) print; next } { print }' "$plan" > "$temp"
    else
        awk -v p="$pattern" '/^\| `[0-9a-f]/ { if ($0 !~ p) print; next } { print }' "$plan" > "$temp"
    fi
    echo "$temp"
}

# --- Parse Arguments ---------------------------------------------------------
while [ $# -gt 0 ]; do
    case "$1" in
        --tier)
            case "$2" in
                starter) TIER="1-starter"; TIER_NAME="Starter" ;;
                builder) TIER="2-builder"; TIER_NAME="Builder" ;;
                scale)   TIER="3-scale";   TIER_NAME="Scale" ;;
                *) fail "Invalid tier: $2. Use starter, builder, or scale." ;;
            esac ; shift 2 ;;
        --tracker)
            case "$2" in
                beads)  TRACKER="beads" ;;
                none)   TRACKER="none" ;;
                *) fail "Invalid tracker: $2. Use beads or none." ;;
            esac ; shift 2 ;;
        --target)      TARGET_DIR="$2" ; shift 2 ;;
        --dry-run)     DRY_RUN=true ; shift ;;
        --use-plan)    USE_PLAN="$2" ; shift 2 ;;
        --detail)      DETAIL_HASHES="$2" ; shift 2 ;;
        --apply)       APPLY_HASHES="$2" ; shift 2 ;;
        --exclude)     EXCLUDE_HASHES="$2" ; shift 2 ;;
        --interactive)  INTERACTIVE=true ; shift ;;
        --dangerous)   DANGEROUS=true ; shift ;;
        --help|-h)
            cat <<'HELP'
update.sh — Update kit files via LLM-assisted merge

USAGE
  ./update.sh --dry-run                                    Generate plan
  ./update.sh --use-plan plan.md --interactive              Review each change
  ./update.sh --use-plan plan.md --detail <hash,...>        Explain changes
  ./update.sh --use-plan plan.md --apply <hash,...>         Apply specific
  ./update.sh --use-plan plan.md --exclude <hash,...>       Apply all except
  ./update.sh --use-plan plan.md                            Apply approved/pending
  ./update.sh                                               Detect + apply directly

OPTIONS
  --target <path>              Project directory (default: cwd)
  --tier <starter|builder|scale>   Override auto-detection
  --tracker <beads|github|none>    Override auto-detection
  --dry-run                    Generate plan file with LLM summary
  --use-plan <file>            Use a saved plan file
  --interactive                Walk through each change: approve/deny/comment
  --detail <hash,...>          Explain specific changes via LLM
  --apply <hash,...>           Apply only these changes
  --exclude <hash,...>         Apply all changes except these
  --dangerous                  Skip Claude permission prompts
  --help, -h                   Show this help

INTERACTIVE MODE
  --interactive walks through each change with an LLM explanation, then prompts:
    [a] Allow     — approve this change
    [d] Deny      — reject this change (skipped on apply)
    [s] Skip      — decide later (re-shown on next --interactive run)
    [c] Custom    — type an instruction for Claude (e.g., "keep Playwright tools")
    [f] Diff      — show raw diff (instant, from plan file)
    [e] Expand    — deep analysis with rename detection (instant, from plan file)
    [q] Quit      — save progress and exit

  Progress is saved to the plan file. Resume with the same command.
  On apply: allowed + custom + pending are processed. Denied + skipped are excluded.
  Custom instructions are passed to Claude as per-file guidance during apply.

PLAN FILE
  The plan file is an editable markdown file with a manifest table.
  Delete rows to skip changes. Add comments in the Status column.
  Diffs are embedded at the bottom in HTML comments for --detail.
HELP
            exit 0 ;;
        *)             fail "Unknown option: $1. Use --help for usage." ;;
    esac
done

# =============================================================================
# MODE: --detail (read-only, reads from plan file, no staging needed)
# =============================================================================
if [ -n "$DETAIL_HASHES" ]; then
    [ -z "$USE_PLAN" ] && fail "--detail requires --use-plan <file>."
    [ -f "$USE_PLAN" ] || fail "Plan file not found: $USE_PLAN"
    command -v claude >/dev/null 2>&1 || fail "Claude Code is not installed."

    PLAN_TARGET=$(grep '^Target:' "$USE_PLAN" | sed 's/^Target: *//')
    [ -z "$PLAN_TARGET" ] && PLAN_TARGET="$TARGET_DIR"

    IFS=',' read -ra HASH_LIST <<< "$DETAIL_HASHES"
    for DETAIL_HASH in "${HASH_LIST[@]}"; do
        DETAIL_HASH=$(echo "$DETAIL_HASH" | tr -d ' ')

        # Find manifest entry
        MLINE=$(awk -v h="$DETAIL_HASH" '$0 ~ "^\\| `" h { print; exit }' "$USE_PLAN")
        [ -z "$MLINE" ] && MLINE=$(grep "$DETAIL_HASH" "$USE_PLAN" | head -1 || true)
        if [ -z "$MLINE" ]; then
            warn "No change found for hash: $DETAIL_HASH" ; echo "" ; continue
        fi

        # Extract embedded diff
        DIFF=$(awk -v h="$DETAIL_HASH" '
            $0 == "<!-- BEGIN_DIFF " h " -->" { f=1; next }
            $0 == "<!-- END_DIFF " h " -->" { f=0; next }
            f { print }
        ' "$USE_PLAN")

        # Detect action type
        IS_MERGE=0;  echo "$MLINE" | grep -q "| merge |"  && IS_MERGE=1
        IS_ORPHAN=0; echo "$MLINE" | grep -q "| orphan |" && IS_ORPHAN=1
        IS_ADD=0;    echo "$MLINE" | grep -q "| add |"    && IS_ADD=1
        FILE_REL=$(echo "$MLINE" | sed 's/.*| `\([^`]*\)` |.*/\1/' | tail -1)

        echo ""
        printf "%b\n" "${BOLD}Change detail: ${CYAN}$DETAIL_HASH${NC}"
        echo "$MLINE"
        echo ""

        if [ -n "$DIFF" ]; then
            # Has embedded diff (update or merge)
            if [ "$IS_MERGE" -eq 1 ]; then
                printf "%b\n" "${DIM}--- Merge: sections to add ---${NC}"
                echo "$DIFF"
                echo ""
                printf "%b\n" "${BOLD}Generating explanation...${NC}" ; echo ""
                PROMPT="This is a MERGE — only listed sections will be ADDED. No existing content removed. Explain what each section provides. Check if any 'missing' sections already exist under different names or numbers (renumbering is common). Do not ask questions or offer to make changes — analysis only."
            else
                printf "%b\n" "${DIM}--- Unified diff ---${NC}"
                echo "$DIFF"
                echo ""
                printf "%b\n" "${BOLD}Generating explanation...${NC}" ; echo ""
                PROMPT="Explain this diff concisely. Group by theme. Under 10 bullet points. Focus on what matters to the user. Analysis only — do not ask questions or offer to make changes."
            fi
            PROMPT="$PROMPT Context: $MLINE $DIFF"
            echo "$PROMPT" | claude -p --allowedTools "" 2>&1 | render_md

        elif [ "$IS_ORPHAN" -eq 1 ] && [ -f "$PLAN_TARGET/.claude/$FILE_REL" ]; then
            # Orphan — read the actual file
            printf "%b\n" "${YELLOW}Orphaned file${NC} — not in current kit templates."
            echo ""
            printf "%b\n" "${DIM}--- File contents (first 40 lines) ---${NC}"
            head -40 "$PLAN_TARGET/.claude/$FILE_REL"
            echo ""
            printf "%b\n" "${BOLD}Generating analysis...${NC}" ; echo ""
            CONTENT=$(head -60 "$PLAN_TARGET/.claude/$FILE_REL")
            echo "Analyze this orphaned file. 1) What it does. 2) User-created or old kit artifact? 3) Keep, delete, or review? 3-5 lines. File: $FILE_REL Contents: $CONTENT" \
                | claude -p --allowedTools "" 2>&1 | render_md

        elif [ "$IS_ADD" -eq 1 ]; then
            printf "%b\n" "${GREEN}New file${NC} — will be added from kit templates."
            echo ""
            printf "%b\n" "${BOLD}Generating summary...${NC}" ; echo ""
            echo "New file '$FILE_REL' will be added from kit templates. Explain what it provides and why. 2-3 lines." \
                | claude -p --allowedTools "" 2>&1 | render_md
        else
            echo "No details available for this entry."
        fi

        echo ""
        [ ${#HASH_LIST[@]} -gt 1 ] && printf "%b\n" "${DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    done
    exit 0
fi

# =============================================================================
# MODE: --interactive (walk through each change, save status to plan file)
# =============================================================================
if [ "$INTERACTIVE" = true ]; then
    [ -z "$USE_PLAN" ] && fail "--interactive requires --use-plan <file>."
    [ -f "$USE_PLAN" ] || fail "Plan file not found: $USE_PLAN"

    PLAN_TARGET=$(grep '^Target:' "$USE_PLAN" | sed 's/^Target: *//')
    [ -z "$PLAN_TARGET" ] && PLAN_TARGET="$TARGET_DIR"
    UPDATE_ABS="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"

    command -v claude >/dev/null 2>&1 || fail "Claude Code is not installed."

    # Read tier/tracker from plan file header
    PLAN_TIER=$(grep '^Tier:' "$USE_PLAN" | sed 's/^Tier: *//')
    PLAN_TRACKER=$(grep '^Tracker:' "$USE_PLAN" | sed 's/^Tracker: *//')

    # Map tier name to directory
    case "$PLAN_TIER" in
        Scale)   I_TIER="3-scale" ;;
        Builder) I_TIER="2-builder" ;;
        Starter) I_TIER="1-starter" ;;
        *)       fail "Unknown tier in plan: $PLAN_TIER" ;;
    esac

    I_TEMPLATE_DIR="$REPO_DIR/templates/$I_TIER"
    [ -d "$I_TEMPLATE_DIR" ] || fail "Template directory not found: $I_TEMPLATE_DIR"

    # Map tracker
    case "$PLAN_TRACKER" in
        none) I_TRACKER_KEY="none" ;;
        *)    I_TRACKER_KEY="beads" ;;
    esac

    # Stage templates (same as dry-run does)
    info "Staging templates for apply..."
    STAGING_DIR=$(mktemp -d)
    trap 'rm -rf "$STAGING_DIR"' EXIT

    cp -r "$I_TEMPLATE_DIR"/* "$STAGING_DIR/" 2>/dev/null || true
    for d in .archive .github; do
        [ -d "$I_TEMPLATE_DIR/$d" ] && cp -r "$I_TEMPLATE_DIR/$d" "$STAGING_DIR/"
    done

    while IFS= read -r f; do
        grep -q '<!-- tracker:' "$f" 2>/dev/null && strip_tracker_blocks "$f" "$I_TRACKER_KEY"
    done < <(find "$STAGING_DIR" \( -name "*.md" -o -name "*.yaml" \) 2>/dev/null)

    # work-item-templates.md is now tracker-agnostic (conditional blocks already stripped above)

    ok "Templates staged"

    # Read project stack for per-file apply context
    ISTACK=""
    for sf in architecture.md infra.md; do
        [ -f "$PLAN_TARGET/.claude/$sf" ] || continue
        ISTACK="$(head -80 "$PLAN_TARGET/.claude/$sf")"
        break
    done

    CLAUDE_IARGS=("--allowedTools" "Read,Write,Edit,Glob,Grep,Bash" "--add-dir" "$PLAN_TARGET")
    [ "$DANGEROUS" = true ] && CLAUDE_IARGS=("--dangerously-skip-permissions")

    # Helper: apply a single file change via claude -p with question loop
    apply_one() {
        local hash="$1" action="$2" rel="$3" instruction="$4"
        local src="$STAGING_DIR/$rel"
        local dest="$PLAN_TARGET/.claude/$rel"
        local diff_content
        diff_content=$(get_diff "$hash")

        # Determine destination for root files
        if [ "$rel" = ".github/PULL_REQUEST_TEMPLATE.md" ]; then
            dest="$PLAN_TARGET/$rel"
        fi

        local AP="You are applying a single kit update to: $rel"
        AP="$AP Action: $action"
        AP="$AP Staged template: $src"
        AP="$AP Project file: $dest"

        if [ "$action" = "update" ]; then
            AP="$AP Copy the staged template to the project file. If the project file has project-specific additions (custom tools, framework patterns), merge them into the new version."
        elif [ "$action" = "merge" ]; then
            AP="$AP This file has significant customizations. Read BOTH versions. Add missing template sections to the project file. PRESERVE all existing project content. The project version is the base — enrich, don't replace."
        elif [ "$action" = "add" ]; then
            AP="$AP Copy the staged template to the project. Create parent directories if needed."
        elif [ "$action" = "orphan" ]; then
            AP="$AP This file is not in the current kit. Delete it only if the user confirms."
        fi

        if [ -n "$instruction" ]; then
            AP="$AP USER INSTRUCTION: $instruction"
        fi

        if [ -n "$diff_content" ]; then
            AP="$AP DIFF: $diff_content"
        fi

        # Only include stack context for agent files (where tools/frameworks matter)
        if [ -n "$ISTACK" ] && echo "$rel" | grep -q "^agents/"; then
            AP="$AP PROJECT STACK (adapt agent tools to this): $ISTACK"
        fi

        AP="$AP IMPORTANT: The .claude/ directory blocks the Edit tool. Use the Write tool to create/overwrite files, or Bash with heredoc/cat for modifications. Do NOT use Edit on .claude/ files."
        AP="$AP If you need clarification, ask a SHORT question (one line)."
        AP="$AP When done, start your final line with DONE: followed by a one-line summary."

        echo ""
        printf "%b\n" "  ${BOLD}Applying $rel...${NC}"
        echo ""

        cd "$PLAN_TARGET"

        # Initial call (timed)
        local OUTPUT APPLY_START APPLY_END APPLY_SECS
        APPLY_START=$(date +%s)
        OUTPUT=$(echo "$AP" | claude -p "${CLAUDE_IARGS[@]}" 2>&1)
        echo "$OUTPUT" | render_md

        # Question/continuation loop
        # Check if Claude asked a question (? in last 5 lines) or didn't complete (no DONE)
        MAX_ROUNDS=3
        ROUND=0
        while [ "$ROUND" -lt "$MAX_ROUNDS" ]; do
            # Check if Claude is done
            if echo "$OUTPUT" | grep -qi "^DONE\|^done:"; then
                break
            fi

            # Check if Claude asked a question or needs permission
            HAS_QUESTION=$(echo "$OUTPUT" | tail -5 | grep -c '[a-zA-Z].*?' || true)
            HAS_PERMISSION=$(echo "$OUTPUT" | grep -ci 'permission\|approve\|grant\|would you like' || true)

            if [ "$HAS_QUESTION" -gt 0 ] || [ "$HAS_PERMISSION" -gt 0 ]; then
                echo ""
                printf "%b" "  ${CYAN}Claude needs input. Your response (or 'skip' to let Claude decide): ${NC}"
                read -r user_response < /dev/tty

                if [ "$user_response" = "skip" ] || [ -z "$user_response" ]; then
                    printf "%b\n" "  ${DIM}Proceeding with defaults${NC}"
                    OUTPUT=$(echo "Proceed with your best judgment. Use Write tool or Bash. Start final line with DONE:" | claude -p --continue "${CLAUDE_IARGS[@]}" 2>&1)
                else
                    OUTPUT=$(echo "$user_response" | claude -p --continue "${CLAUDE_IARGS[@]}" 2>&1)
                fi
                echo "$OUTPUT" | render_md
            else
                # No question, no DONE — Claude may have just explained without acting
                # Give it one more push
                OUTPUT=$(echo "Now apply the changes. Use Write tool or Bash. Start final line with DONE:" | claude -p --continue "${CLAUDE_IARGS[@]}" 2>&1)
                echo "$OUTPUT" | render_md
            fi
            ROUND=$((ROUND + 1))
        done

        APPLY_END=$(date +%s)
        APPLY_SECS=$((APPLY_END - APPLY_START))

        echo ""
        if echo "$OUTPUT" | grep -qi "^DONE\|^done:"; then
            DONE_LINE=$(echo "$OUTPUT" | grep -i "^DONE" | tail -1 | sed 's/^[Dd][Oo][Nn][Ee]:* *//')
            printf "%b\n" "  ${GREEN}✓ ${DONE_LINE:-Applied}${NC} ${DIM}(${APPLY_SECS}s)${NC}"
        else
            printf "%b\n" "  ${YELLOW}⚠ Claude didn't confirm completion after $MAX_ROUNDS rounds — verify manually${NC} ${DIM}(${APPLY_SECS}s)${NC}"
        fi
    }

    # Helper: update status for a hash in the plan file
    set_status() {
        local hash="$1" new_status="$2"
        awk -v h="$hash" -v s="$new_status" '
            /^\| `/ && index($0, h) { sub(/\| [^|]*\|[[:space:]]*$/, "| " s " |") }
            { print }
        ' "$USE_PLAN" > "${USE_PLAN}.tmp" && mv "${USE_PLAN}.tmp" "$USE_PLAN"
    }

    # Helper: read pre-generated content from plan file by block type
    get_block() {
        local type="$1" hash="$2"
        awk -v h="$hash" -v t="$type" '
            $0 == "<!-- BEGIN_" t " " h " -->" { f=1; next }
            $0 == "<!-- END_" t " " h " -->" { f=0; next }
            f { print }
        ' "$USE_PLAN"
    }

    get_explanation() { get_block "EXPLAIN" "$1"; }
    get_detail()      { get_block "DETAIL" "$1"; }
    get_diff()        { get_block "DIFF" "$1"; }

    # Build ordered list of rows
    declare -a ROW_HASHES=() ROW_ACTIONS=() ROW_FILES=() ROW_LINES=() ROW_STATUSES=() ROW_RAW=()
    while IFS= read -r row; do
        ROW_HASHES+=(  "$(echo "$row" | sed 's/.*`\([0-9a-f]*\)`.*/\1/' | head -1)")
        ROW_ACTIONS+=( "$(echo "$row" | awk -F'|' '{gsub(/^ +| +$/, "", $3); print $3}')")
        ROW_FILES+=(   "$(echo "$row" | awk -F'`' '{print $4}')")
        ROW_LINES+=(   "$(echo "$row" | awk -F'|' '{gsub(/^ +| +$/, "", $5); print $5}')")
        ROW_STATUSES+=("$(echo "$row" | awk -F'|' '{gsub(/^ +| +$/, "", $6); print $6}')")
        ROW_RAW+=(     "$row")
    done < <(grep '^| `' "$USE_PLAN")

    TOTAL_ROWS=${#ROW_HASHES[@]}

    echo ""
    printf "%b\n" "${BOLD}Interactive review — $TOTAL_ROWS changes${NC}"
    printf "%b\n" "${DIM}[a]llow [d]eny [s]kip [c]ustom di[f]f [e]xpand [q]uit${NC}"
    echo ""

    # Walk through each item
    IDX=0
    while [ "$IDX" -lt "$TOTAL_ROWS" ]; do
        HASH="${ROW_HASHES[$IDX]}"
        ACTION="${ROW_ACTIONS[$IDX]}"
        FILE_REL="${ROW_FILES[$IDX]}"
        FILE_LINES="${ROW_LINES[$IDX]}"
        ROW="${ROW_RAW[$IDX]}"

        # Re-read status from plan file (may have been updated)
        CUR_STATUS=$(grep "\`$HASH\`" "$USE_PLAN" | head -1 | awk -F'|' '{gsub(/^ +| +$/, "", $6); print $6}')

        # Skip already-decided items
        if echo "$CUR_STATUS" | grep -q '^applied\|^denied'; then
            IDX=$((IDX + 1))
            continue
        fi

        # Color the action
        case "$ACTION" in
            update) ACOLOR="${YELLOW}" ;;
            add)    ACOLOR="${GREEN}" ;;
            orphan) ACOLOR="${RED}" ;;
            merge)  ACOLOR="${CYAN}" ;;
            *)      ACOLOR="${NC}" ;;
        esac

        # Header
        printf "%b\n" "${DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        printf "%b\n" "${DIM}[$((IDX+1))/$TOTAL_ROWS]${NC} ${CYAN}$HASH${NC}  ${ACOLOR}$ACTION${NC}  $FILE_REL  ${DIM}($FILE_LINES lines)${NC}"
        echo ""

        # Show existing custom instruction if any
        if echo "$CUR_STATUS" | grep -q '^custom:'; then
            printf "%b\n" "  ${CYAN}Custom: $(echo "$CUR_STATUS" | sed 's/^custom: *//')${NC}"
            echo ""
        fi

        # Show pre-generated explanation
        EXPLANATION=$(get_explanation "$HASH")
        echo "$EXPLANATION" | render_md
        echo ""

        # Prompt
        printf "%b\n" "${DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

        while true; do
            if [ "$ACTION" = "orphan" ]; then
                printf "%b " "[${GREEN}a${NC}]llow ${DIM}(delete)${NC}  [${RED}d${NC}]eny ${DIM}(keep)${NC}  [${DIM}s${NC}]kip  [${CYAN}c${NC}]ustom  di[${YELLOW}f${NC}]f  [${YELLOW}e${NC}]xpand  [q]uit"
            else
                printf "%b " "[${GREEN}a${NC}]llow  [${RED}d${NC}]eny  [${DIM}s${NC}]kip  [${CYAN}c${NC}]ustom  di[${YELLOW}f${NC}]f  [${YELLOW}e${NC}]xpand  [q]uit"
            fi
            read -r -n 1 choice < /dev/tty
            echo ""

            case "$choice" in
                a|A)
                    if [ "$ACTION" = "update" ] || [ "$ACTION" = "add" ]; then
                        # Simple copy — no LLM needed
                        DEST_FILE="$PLAN_TARGET/.claude/$FILE_REL"
                        SRC_FILE="$STAGING_DIR/$FILE_REL"
                        [ "$FILE_REL" = ".github/PULL_REQUEST_TEMPLATE.md" ] && DEST_FILE="$PLAN_TARGET/$FILE_REL"
                        mkdir -p "$(dirname "$DEST_FILE")"
                        cp "$SRC_FILE" "$DEST_FILE"
                        printf "%b\n" "  ${GREEN}✓ Copied from template${NC} ${DIM}(0s)${NC}"
                    elif [ "$ACTION" = "orphan" ]; then
                        # Orphan allow = delete the file
                        ORPHAN_FILE="$PLAN_TARGET/.claude/$FILE_REL"
                        if [ -f "$ORPHAN_FILE" ]; then
                            rm "$ORPHAN_FILE"
                            printf "%b\n" "  ${GREEN}✓ Deleted${NC} ${DIM}(0s)${NC}"
                        else
                            printf "%b\n" "  ${DIM}File already removed${NC}"
                        fi
                    else
                        # Merge — needs LLM
                        apply_one "$HASH" "$ACTION" "$FILE_REL" ""
                    fi
                    set_status "$HASH" "applied"
                    break ;;
                d|D)
                    set_status "$HASH" "denied"
                    printf "%b\n" "  ${RED}Denied${NC}"
                    break ;;
                s|S)
                    set_status "$HASH" "skip"
                    printf "%b\n" "  ${DIM}Skipped — will revisit${NC}"
                    break ;;
                c|C)
                    printf "%b" "  ${CYAN}Instruction for Claude: ${NC}"
                    read -r custom_text < /dev/tty
                    if [ -n "$custom_text" ]; then
                        apply_one "$HASH" "$ACTION" "$FILE_REL" "$custom_text"
                        set_status "$HASH" "applied: $custom_text"
                    else
                        printf "%b\n" "  ${DIM}Empty — no instruction added${NC}"
                    fi
                    break ;;
                f|F)
                    # Show raw diff from plan
                    echo ""
                    DIFF_CONTENT=$(get_diff "$HASH")
                    if [ -n "$DIFF_CONTENT" ]; then
                        echo "$DIFF_CONTENT" | render_md
                    else
                        printf "%b\n" "${DIM}No diff embedded for this entry.${NC}"
                    fi
                    echo ""
                    ;; # Re-prompt
                e|E)
                    # Show expanded analysis from plan
                    echo ""
                    DETAIL_CONTENT=$(get_detail "$HASH")
                    if [ -n "$DETAIL_CONTENT" ]; then
                        echo "$DETAIL_CONTENT" | render_md
                    else
                        printf "%b\n" "${DIM}No expanded analysis available.${NC}"
                    fi
                    echo ""
                    ;; # Re-prompt
                q|Q)
                    echo ""
                    ok "Progress saved to $USE_PLAN"
                    echo ""
                    NAPPLIED=$(grep -c '| applied' "$USE_PLAN" || true)
                    NDENIED=$(grep -c '| denied' "$USE_PLAN" || true)
                    NSKIP=$(grep -c '| skip |' "$USE_PLAN" || true)
                    NPENDING=$(grep -c '| pending |' "$USE_PLAN" || true)
                    printf "  %b\n" "${GREEN}$NAPPLIED applied${NC}  ${RED}$NDENIED denied${NC}  ${DIM}$NSKIP skipped${NC}  ${DIM}$NPENDING pending${NC}"
                    echo ""
                    printf "%b\n" "  Resume:  ${GREEN}${UPDATE_ABS} --use-plan $USE_PLAN --interactive${NC}"
                    printf "%b\n" "  Apply:   ${GREEN}${UPDATE_ABS} --use-plan $USE_PLAN${NC}"
                    echo ""
                    exit 0 ;;
                *)
                    printf "%b\n" "  ${DIM}[a]llow [d]eny [s]kip [c]ustom di[f]f [e]xpand [q]uit${NC}" ;;
            esac
        done
        echo ""
        IDX=$((IDX + 1))
    done

    # All items reviewed
    echo ""
    printf "%b\n" "${DIM}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    ok "Review complete"
    echo ""
    NAPPLIED=$(grep -c '| applied' "$USE_PLAN" || true)
    NDENIED=$(grep -c '| denied' "$USE_PLAN" || true)
    NSKIP=$(grep -c '| skip |' "$USE_PLAN" || true)
    NPENDING=$(grep -c '| pending |' "$USE_PLAN" || true)
    printf "  %b\n" "${GREEN}$NAPPLIED applied${NC}  ${RED}$NDENIED denied${NC}  ${DIM}$NSKIP skipped${NC}  ${DIM}$NPENDING pending${NC}"

    if [ "$NSKIP" -gt 0 ] || [ "$NPENDING" -gt 0 ]; then
        echo ""
        printf "%b\n" "  ${DIM}$((NSKIP + NPENDING)) items remaining — re-run --interactive to continue${NC}"
    fi

    echo ""
    printf "%b\n" "  Apply:   ${GREEN}${UPDATE_ABS} --use-plan $USE_PLAN${NC}"
    printf "%b\n" "  Resume:  ${GREEN}${UPDATE_ABS} --use-plan $USE_PLAN --interactive${NC}"
    echo ""
    exit 0
fi

# =============================================================================
# MODE: --apply / --exclude (filter plan, then fall through to apply)
# =============================================================================
if [ -n "$APPLY_HASHES" ]; then
    [ -z "$USE_PLAN" ] && fail "--apply requires --use-plan <file>."
    [ -f "$USE_PLAN" ] || fail "Plan file not found: $USE_PLAN"
    PATTERN=$(build_hash_pattern "$APPLY_HASHES")
    USE_PLAN=$(filter_plan "$USE_PLAN" "$PATTERN" "keep")
    IFS=',' read -ra _TMP <<< "$APPLY_HASHES"
    MATCHED=$(grep -c '^\| `' "$USE_PLAN" || echo 0)
    info "Applying $MATCHED of ${#_TMP[@]} requested changes"
fi

if [ -n "$EXCLUDE_HASHES" ]; then
    [ -z "$USE_PLAN" ] && fail "--exclude requires --use-plan <file>."
    [ -f "$USE_PLAN" ] || fail "Plan file not found: $USE_PLAN"
    PATTERN=$(build_hash_pattern "$EXCLUDE_HASHES")
    USE_PLAN=$(filter_plan "$USE_PLAN" "$PATTERN" "remove")
    IFS=',' read -ra _TMP <<< "$EXCLUDE_HASHES"
    REMAINING=$(grep -c '^\| `' "$USE_PLAN" || echo 0)
    info "Applying $REMAINING changes (${#_TMP[@]} excluded)"
fi

# =============================================================================
# COMMON: Prerequisites + Detection
# =============================================================================
command -v claude >/dev/null 2>&1 || fail "Claude Code is not installed."
[ -d "$TARGET_DIR/.claude" ] || fail "No .claude/ directory found in $TARGET_DIR. Use bootstrap.sh for new projects."

# Detect tier
if [ -z "$TIER" ]; then
    if   [ -f "$TARGET_DIR/.claude/architecture.md" ];                                    then TIER="3-scale";   TIER_NAME="Scale"
    elif [ -f "$TARGET_DIR/.claude/security.md" ] || [ -d "$TARGET_DIR/.claude/agents" ]; then TIER="2-builder"; TIER_NAME="Builder"
    elif [ -f "$TARGET_DIR/.claude/prd.md" ];                                             then TIER="1-starter"; TIER_NAME="Starter"
    else fail "Could not detect tier. Use --tier to specify."
    fi
    info "Detected tier: $TIER_NAME"
fi

# Detect tracker
# Note: rules/work-item-templates.md (and legacy rules/bead-templates.md) are
# tracker-agnostic — their presence indicates 3-scale tier, not the tracker.
# Use .beads/ directory or workflow.md content as the authoritative tracker signal.
if [ -z "$TRACKER" ]; then
    if   [ -d "$TARGET_DIR/.beads" ]; then TRACKER="beads"
    elif [ -f "$TARGET_DIR/.claude/rules/workflow.md" ] && grep -q "^bd \|\`bd " "$TARGET_DIR/.claude/rules/workflow.md" 2>/dev/null; then TRACKER="beads"
    else TRACKER="none"
    fi
    info "Detected tracker: $TRACKER"
fi

TEMPLATE_DIR="$REPO_DIR/templates/$TIER"
[ -d "$TEMPLATE_DIR" ] || fail "Template directory not found: $TEMPLATE_DIR"

case "$TRACKER" in
    none) TRACKER_KEY="none" ;;
    *)    TRACKER_KEY="beads" ;;
esac

KIT_VERSION=$(git -C "$REPO_DIR" describe --tags --always 2>/dev/null || echo "unknown")

# =============================================================================
# COMMON: Stage templates (tracker-stripped)
# =============================================================================
info "Preparing updated templates..."

STAGING_DIR=$(mktemp -d)
trap 'rm -rf "$STAGING_DIR"' EXIT

cp -r "$TEMPLATE_DIR"/* "$STAGING_DIR/" 2>/dev/null || true
for d in .archive .github; do
    [ -d "$TEMPLATE_DIR/$d" ] && cp -r "$TEMPLATE_DIR/$d" "$STAGING_DIR/"
done

while IFS= read -r f; do
    grep -q '<!-- tracker:' "$f" 2>/dev/null && strip_tracker_blocks "$f" "$TRACKER_KEY"
done < <(find "$STAGING_DIR" \( -name "*.md" -o -name "*.yaml" \) 2>/dev/null)

# work-item-templates.md is now tracker-agnostic (conditional blocks already stripped above)

ok "Templates staged (tracker: $TRACKER)"

# =============================================================================
# COMMON: Build manifest
# =============================================================================
info "Collecting diffs..."

declare -a M_HASH=() M_ACTION=() M_REL=() M_LINES=() M_DIFF=()
UNCHANGED=0

KIT_DIRS="commands agents skills hooks"
KIT_RULES="workflow.md workflow-planning.md workflow-execution.md workflow-session.md workflow-agents.md pull-requests.md work-item-templates.md"
USER_RULES="standards.md development-standards.md"

record() {
    local action="$1" rel="$2" src="$3" dest="$4"
    local h; h=$(file_hash "$rel")
    local lines=0 diff=""

    # For updates: check if project file has diverged significantly from template
    # Diverged = project has sections the template doesn't (customizations worth preserving)
    if [ "$action" = "update" ] && [ -f "$dest" ] && [ -f "$src" ]; then
        local dest_sections src_sections extra_count
        dest_sections=$(grep -c '^## \|^### ' "$dest" 2>/dev/null || echo 0)
        src_sections=$(grep -c '^## \|^### ' "$src" 2>/dev/null || echo 0)
        extra_count=$( (comm -13 <(grep '^## \|^### ' "$src" 2>/dev/null | sort) <(grep '^## \|^### ' "$dest" 2>/dev/null | sort) || true) | grep -c '.' || true)
        # If project has 3+ sections not in template, it's been heavily customized
        if [ "$extra_count" -ge 3 ]; then
            action="merge"
        fi
    fi

    case "$action" in
        update)
            lines=$( (diff --unified=0 "$dest" "$src" 2>/dev/null || true) | tail -n +3 | grep -c '^[+-]' || echo 0)
            diff=$( (diff --unified=3 "$dest" "$src" 2>/dev/null || true) )
            ;;
        merge)
            local tmpl_sec proj_sec missing extra
            tmpl_sec=$(grep '^## \|^### ' "$src" | sort)
            proj_sec=$(grep '^## \|^### ' "$dest" | sort)
            missing=$(comm -23 <(echo "$tmpl_sec") <(echo "$proj_sec"))
            extra=$(comm -13 <(echo "$tmpl_sec") <(echo "$proj_sec"))
            local missing_count extra_count
            missing_count=$(echo "$missing" | grep -c '.' || echo 0)
            extra_count=$(echo "$extra" | grep -c '.' || echo 0)
            lines=$((missing_count + extra_count))
            diff="Project file has significant customizations ($(wc -l < "$dest" | tr -d ' ')L vs template $(wc -l < "$src" | tr -d ' ')L).

Sections in template but missing from project:
$missing

Sections in project but not in template (project customizations — preserve these):
$extra

MERGE STRATEGY: Add missing template sections. Preserve all project-specific sections and customizations. Do not replace — enrich."
            ;;
        add)    lines=$(wc -l < "$src" | tr -d ' ') ;;
        orphan) lines=$(wc -l < "$dest" | tr -d ' ') ;;
    esac

    M_HASH+=("$h"); M_ACTION+=("$action"); M_REL+=("$rel"); M_LINES+=("$lines"); M_DIFF+=("$diff")
}

# Kit-managed directories: updates + adds
for dir in $KIT_DIRS; do
    [ -d "$STAGING_DIR/$dir" ] || continue
    while IFS= read -r src; do
        rel="${src#$STAGING_DIR/}"; dest="$TARGET_DIR/.claude/$rel"
        if [ -f "$dest" ]; then
            diff -q "$src" "$dest" >/dev/null 2>&1 && UNCHANGED=$((UNCHANGED+1)) || record "update" "$rel" "$src" "$dest"
        else
            record "add" "$rel" "$src" "$dest"
        fi
    done < <(find "$STAGING_DIR/$dir" -type f)
done

# Kit-managed directories: orphans
for dir in $KIT_DIRS; do
    [ -d "$TARGET_DIR/.claude/$dir" ] || continue
    while IFS= read -r dest; do
        rel="${dest#$TARGET_DIR/.claude/}"; src="$STAGING_DIR/$rel"
        [ -f "$src" ] || record "orphan" "$rel" "" "$dest"
    done < <(find "$TARGET_DIR/.claude/$dir" -type f)
done

# Kit-managed rule files
for rf in $KIT_RULES; do
    src="$STAGING_DIR/rules/$rf"; dest="$TARGET_DIR/.claude/rules/$rf"
    [ -f "$src" ] || continue
    if [ -f "$dest" ]; then
        diff -q "$src" "$dest" >/dev/null 2>&1 && UNCHANGED=$((UNCHANGED+1)) || record "update" "rules/$rf" "$src" "$dest"
    else
        record "add" "rules/$rf" "$src" "$dest"
    fi
done

# User-managed rule files: seed if missing, never overwrite
for rf in $USER_RULES; do
    src="$STAGING_DIR/rules/$rf"; dest="$TARGET_DIR/.claude/rules/$rf"
    [ -f "$src" ] && [ ! -f "$dest" ] && record "add" "rules/$rf" "$src" "$dest"
done

# Root files
for rf in .github/PULL_REQUEST_TEMPLATE.md; do
    src="$STAGING_DIR/$rf"; dest="$TARGET_DIR/$rf"
    [ -f "$src" ] || continue
    if [ -f "$dest" ]; then
        diff -q "$src" "$dest" >/dev/null 2>&1 && UNCHANGED=$((UNCHANGED+1)) || record "update" "$rf" "$src" "$dest"
    else
        record "add" "$rf" "$src" "$dest"
    fi
done

# claude.md: merge candidate
if [ -f "$STAGING_DIR/claude.md" ] && [ -f "$TARGET_DIR/.claude/claude.md" ]; then
    diff -q "$STAGING_DIR/claude.md" "$TARGET_DIR/.claude/claude.md" >/dev/null 2>&1 || \
        record "merge" "claude.md" "$STAGING_DIR/claude.md" "$TARGET_DIR/.claude/claude.md"
fi

TOTAL=${#M_HASH[@]}
ok "Found $TOTAL changes, $UNCHANGED unchanged"

# =============================================================================
# Filter manifest against plan (if --use-plan provided)
# =============================================================================
if [ -n "$USE_PLAN" ] && [ -f "$USE_PLAN" ]; then
    info "Filtering against plan: $(basename "$USE_PLAN")"
    # Include: approved, custom:*, pending. Exclude: denied*, skip
    PLAN_HASHES=$(grep '^| `' "$USE_PLAN" | grep -v '| denied' | grep -v '| skip |' | sed 's/^| `\([^`]*\)`.*/\1/')

    declare -a F_HASH=() F_ACTION=() F_REL=() F_LINES=() F_DIFF=()
    SKIPPED=0
    for i in "${!M_HASH[@]}"; do
        if echo "$PLAN_HASHES" | grep -q "^${M_HASH[$i]}$"; then
            F_HASH+=("${M_HASH[$i]}"); F_ACTION+=("${M_ACTION[$i]}")
            F_REL+=("${M_REL[$i]}"); F_LINES+=("${M_LINES[$i]}"); F_DIFF+=("${M_DIFF[$i]}")
        else
            SKIPPED=$((SKIPPED+1))
        fi
    done
    M_HASH=("${F_HASH[@]+"${F_HASH[@]}"}"); M_ACTION=("${F_ACTION[@]+"${F_ACTION[@]}"}")
    M_REL=("${F_REL[@]+"${F_REL[@]}"}"); M_LINES=("${F_LINES[@]+"${F_LINES[@]}"}"); M_DIFF=("${F_DIFF[@]+"${F_DIFF[@]}"}")
    TOTAL=${#M_HASH[@]}
    [ "$SKIPPED" -gt 0 ] && ok "Applying $TOTAL changes ($SKIPPED skipped)" || ok "Applying all $TOTAL changes"
fi

# =============================================================================
# MODE: --dry-run
# =============================================================================
if [ "$DRY_RUN" = true ]; then
    PLAN_FILE="$TARGET_DIR/update-plan-${TIER}-$(date +%Y%m%d-%H%M%S).md"

    # Count by action
    NU=0; NA=0; NO=0; NM=0
    for a in "${M_ACTION[@]}"; do
        case "$a" in update) NU=$((NU+1));; add) NA=$((NA+1));; orphan) NO=$((NO+1));; merge) NM=$((NM+1));; esac
    done

    # Quick exit if nothing to do
    if [ "$TOTAL" -eq 0 ]; then
        echo "" ; ok "Already up to date — $KIT_VERSION, $UNCHANGED files checked." ; echo "" ; exit 0
    fi

    # Build compact manifest text for LLM
    MTXT=""
    for i in "${!M_HASH[@]}"; do
        MTXT="$MTXT
${M_HASH[$i]}|${M_ACTION[$i]}|${M_REL[$i]}|${M_LINES[$i]} lines"
    done

    # Generate LLM summary
    echo ""
    SP="You are summarizing a kit update plan for a developer. Be concise and direct."
    SP="$SP Project: $TARGET_DIR | Kit: $KIT_VERSION | Tier: $TIER_NAME | Tracker: $TRACKER"
    SP="$SP Stats: $NU updated, $NA added, $NO orphaned, $NM merge, $UNCHANGED unchanged"
    SP="$SP Changes: $MTXT"
    SP="$SP"
    SP="$SP Output EXACTLY this structure, nothing else:"
    SP="$SP Line 1: 'Update available — <kit version>'"
    SP="$SP Blank line, then 'What's changing:' + 2-4 sentence thematic narrative."
    SP="$SP Then sections for each action group that has entries:"
    SP="$SP 'Updated (N)' — group by area, show hash + file + lines per entry"
    SP="$SP 'New files (N)' — group by directory, hash per file"
    SP="$SP 'Orphaned files (N)' — warning symbol, distinguish kit renames vs user-created, hash per file"
    SP="$SP 'Merge needed' — note which sections are new"
    SP="$SP Final line: 'N updated, N added, N orphaned, N unchanged'"
    SP="$SP Under 60 lines. Hashes as identifiers. Plain text, 2-space indent, no markdown headers."

    SUMMARY=$(echo "$SP" | claude -p --allowedTools "" 2>&1)
    if [ $? -ne 0 ] || [ -z "$SUMMARY" ]; then
        SUMMARY="Update available — $KIT_VERSION ($NU updated, $NA added, $NO orphaned, $UNCHANGED unchanged)"
        for i in "${!M_HASH[@]}"; do
            SUMMARY="$SUMMARY
  ${M_HASH[$i]}  ${M_ACTION[$i]}  ${M_REL[$i]}  ${M_LINES[$i]} lines"
        done
        warn "Could not generate LLM summary — using raw manifest"
    fi

    # Generate per-file explanations in one batch LLM call
    info "Generating per-file explanations..."
    EXPLAIN_INPUT=""
    for i in "${!M_HASH[@]}"; do
        EXPLAIN_INPUT="$EXPLAIN_INPUT
--- ${M_HASH[$i]} | ${M_ACTION[$i]} | ${M_REL[$i]} | ${M_LINES[$i]} lines ---"
        if [ -n "${M_DIFF[$i]}" ]; then
            # Truncate large diffs to keep prompt manageable
            DIFF_EXCERPT=$(echo "${M_DIFF[$i]}" | head -40)
            EXPLAIN_INPUT="$EXPLAIN_INPUT
$DIFF_EXCERPT"
        fi
    done

    EP="For each file change below, write a concise explanation (2-5 bullet points)."
    EP="$EP"
    EP="$EP CRITICAL FORMAT: Separate each file with a marker: ===HASH=== <hash>"
    EP="$EP Example output:"
    EP="$EP"
    EP="$EP ===HASH=== 444baa5d"
    EP="$EP - Adds git branch display to status bar"
    EP="$EP - Updates model name in example"
    EP="$EP"
    EP="$EP ===HASH=== 9e367bc8"
    EP="$EP - Rewrites wrapup with TaskCreate enforcement"
    EP="$EP"
    EP="$EP For 'merge' actions: explain what sections will be added."
    EP="$EP For 'orphan' actions: say whether it looks like a kit rename or user-created file."
    EP="$EP For 'add' actions: explain what the new file provides."
    EP="$EP Keep each explanation under 5 bullets. No markdown headers."
    EP="$EP"
    EP="$EP Files:"
    EP="$EP $EXPLAIN_INPUT"

    EXPLANATIONS=$(echo "$EP" | claude -p --allowedTools "" 2>&1)
    if [ $? -ne 0 ] || [ -z "$EXPLANATIONS" ]; then
        warn "Could not generate per-file explanations"
        EXPLANATIONS=""
    fi

    # Generate expanded per-file analysis (deep dive with rename detection)
    info "Generating expanded analysis..."
    DP="For each file change below, write a detailed analysis."
    DP="$DP"
    DP="$DP CRITICAL FORMAT: Separate each file's analysis with a marker line that says exactly:"
    DP="$DP   ===HASH=== <the 7-char hash>"
    DP="$DP Then the analysis bullets below it. Example:"
    DP="$DP"
    DP="$DP ===HASH=== 444baa5d"
    DP="$DP - Adds git branch display"
    DP="$DP - Updates model version"
    DP="$DP"
    DP="$DP ===HASH=== 9e367bc8"
    DP="$DP - Rewrites wrapup with task enforcement"
    DP="$DP"
    DP="$DP For 'update' actions: explain each theme of change (5-10 bullets)."
    DP="$DP For 'merge' actions: check if 'missing' sections already exist under different names or numbers."
    DP="$DP   If a section is just renumbered, say 'Already exists as [name] — no merge needed.'"
    DP="$DP   If the project is a superset of the template, say 'Zero delta — project already includes all template content.'"
    DP="$DP For 'orphan' actions: analyze if it's a user-created file or old kit artifact. Recommend keep/delete."
    DP="$DP For 'add' actions: explain what the file provides and why it matters."
    DP="$DP"
    DP="$DP Analysis only — do not ask questions or offer to make changes."
    DP="$DP"
    DP="$DP Files:"
    DP="$DP $EXPLAIN_INPUT"

    DETAILS=$(echo "$DP" | claude -p --allowedTools "" 2>&1)
    if [ $? -ne 0 ] || [ -z "$DETAILS" ]; then
        warn "Could not generate expanded analysis"
        DETAILS=""
    fi

    # Write plan file
    {
        cat <<PLAN_HEADER
# Update Plan

Generated: $(date -u +"%Y-%m-%dT%H:%M:%SZ")
Kit version: $KIT_VERSION
Tier: $TIER_NAME
Tracker: $TRACKER
Target: $TARGET_DIR

---

$SUMMARY

---

## Manifest

> **This plan is editable.** Delete rows you don't want applied.
> Run \`--use-plan\` to apply. Only hashes still in this table will be processed.
> Run \`--use-plan <file> --detail <hash>\` to see the full diff for any change.

| Hash | Action | File | Lines | Status |
|------|--------|------|-------|--------|
PLAN_HEADER

        for i in "${!M_HASH[@]}"; do
            echo "| \`${M_HASH[$i]}\` | ${M_ACTION[$i]} | \`${M_REL[$i]}\` | ${M_LINES[$i]} | pending |"
        done

        cat <<PLAN_FOOTER

---

## User-Managed Files (never touched)

- rules/standards.md, rules/development-standards.md
- architecture.md, prd.md, infra.md, security.md, tests.md
- backend.md, frontend.md, data-model.md
- claude.md (content preserved, sections merged), changelog.yaml, handoff.yaml
- settings.local.json
PLAN_FOOTER

        # Embed explanations (for --interactive)
        echo ""
        echo "<!-- EXPLAIN_DATA: Pre-generated per-file explanations. -->"
        echo ""
        if [ -n "$EXPLANATIONS" ]; then
            echo "$EXPLANATIONS" | awk '
            /^===HASH=== / {
                if (hash != "") print "<!-- END_EXPLAIN " hash " -->"
                hash = $2
                print "<!-- BEGIN_EXPLAIN " hash " -->"
                next
            }
            hash != "" { print }
            END { if (hash != "") print "<!-- END_EXPLAIN " hash " -->" }
            '
        fi

        # Embed expanded analysis (for [e]xpand in --interactive)
        echo ""
        echo "<!-- DETAIL_DATA: Pre-generated expanded analysis. -->"
        echo ""
        if [ -n "$DETAILS" ]; then
            echo "$DETAILS" | awk '
            /^===HASH=== / {
                if (hash != "") print "<!-- END_DETAIL " hash " -->"
                hash = $2
                print "<!-- BEGIN_DETAIL " hash " -->"
                next
            }
            hash != "" { print }
            END { if (hash != "") print "<!-- END_DETAIL " hash " -->" }
            '
        fi

        # Embed diffs (for [d]iff in --interactive and --detail)
        echo ""
        echo "<!-- DIFF_DATA: Raw diffs. -->"
        echo ""
        for i in "${!M_HASH[@]}"; do
            [ -n "${M_DIFF[$i]}" ] || continue
            echo "<!-- BEGIN_DIFF ${M_HASH[$i]} -->"
            echo "${M_DIFF[$i]}"
            echo "<!-- END_DIFF ${M_HASH[$i]} -->"
            echo ""
        done
    } > "$PLAN_FILE"

    PLAN_ABS="$(cd "$(dirname "$PLAN_FILE")" && pwd)/$(basename "$PLAN_FILE")"
    UPDATE_ABS="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"

    echo "$SUMMARY" | render_md
    echo ""
    ok "Plan saved to $PLAN_ABS"
    echo ""
    printf "%b\n" "  Inspect:  ${GREEN}${UPDATE_ABS} --use-plan ${PLAN_ABS} --detail <hash>${NC}"
    printf "%b\n" "  Apply:    ${GREEN}${UPDATE_ABS} --use-plan ${PLAN_ABS} --target ${TARGET_DIR}${NC}"
    echo ""
    exit 0
fi

# =============================================================================
# MODE: Apply (interactive Claude session)
# =============================================================================

# Gather user context (retro findings, project standards)
CTX=""
for f in enhancements.md rules/development-standards.md rules/standards.md; do
    path="$TARGET_DIR/.claude/$f"
    [ -f "$path" ] || continue
    CTX="$CTX

=== $f (user-managed — never overwrite) ===
$(cat "$path")
"
done

# Gather project stack info
STACK=""
for f in architecture.md infra.md; do
    [ -f "$TARGET_DIR/.claude/$f" ] || continue
    STACK="$STACK

=== $f (project stack — adapt templates to this) ===
$(head -80 "$TARGET_DIR/.claude/$f")
"
    break
done
[ -f "$TARGET_DIR/.claude/settings.local.json" ] && STACK="$STACK

=== settings.local.json (configured tools and permissions) ===
$(cat "$TARGET_DIR/.claude/settings.local.json")
"

# Build diff/add/orphan sections for prompt, including user comments from plan
DIFFS="" ; ADDS="" ; ORPHANS=""

# Extract user comments from plan file (if --use-plan provided)
get_user_comment() {
    local hash="$1"
    [ -z "$USE_PLAN" ] && return
    [ ! -f "$USE_PLAN" ] && return
    local row
    row=$(grep "^\| \`$hash\`" "$USE_PLAN" | head -1)
    local status
    status=$(echo "$row" | awk -F'|' '{gsub(/^ +| +$/, "", $6); print $6}')
    if echo "$status" | grep -q '^custom:'; then
        echo "$status" | sed 's/^custom: *//'
    elif echo "$status" | grep -q '^comment:'; then
        echo "$status" | sed 's/^comment: *//'
    elif echo "$status" | grep -q '^denied:'; then
        echo "DENIED — $(echo "$status" | sed 's/^denied: *//')"
    fi
}

for i in "${!M_HASH[@]}"; do
    USER_NOTE=$(get_user_comment "${M_HASH[$i]}")
    NOTE_LINE=""
    [ -n "$USER_NOTE" ] && NOTE_LINE="
USER INSTRUCTION: $USER_NOTE"

    case "${M_ACTION[$i]}" in
        update) DIFFS="$DIFFS
=== [${M_HASH[$i]}] ${M_REL[$i]} ===$NOTE_LINE
${M_DIFF[$i]}
" ;;
        add)    ADDS="$ADDS
- [${M_HASH[$i]}] ${M_REL[$i]} (${M_LINES[$i]} lines)${NOTE_LINE}" ;;
        orphan) ORPHANS="$ORPHANS
- [${M_HASH[$i]}] ${M_REL[$i]} (${M_LINES[$i]} lines)${NOTE_LINE}" ;;
        merge)  DIFFS="$DIFFS
=== [${M_HASH[$i]}] ${M_REL[$i]} (MERGE — add new sections, preserve all existing content) ===$NOTE_LINE
${M_DIFF[$i]}
" ;;
    esac
done

# Build prompt
P="You are updating a Claude Code project's kit files from the vibe-md-templates starter kit."
P="$P Project: $TARGET_DIR | Tier: $TIER_NAME | Tracker: $TRACKER | Kit: $KIT_VERSION"
P="$P Staged templates: $STAGING_DIR"
[ -n "$USE_PLAN" ] && P="$P A plan was previously reviewed by the user."
P="$P"
P="$P FILE CATEGORIES:"
P="$P 1. KIT-MANAGED (commands/, agents/, skills/, hooks/, rules/workflow.md, rules/workflow-{planning,execution,session,agents}.md, rules/pull-requests.md, rules/work-item-templates.md, .github/PULL_REQUEST_TEMPLATE.md): Update from staged templates."
P="$P 2. USER-MANAGED (rules/standards.md, rules/development-standards.md, enhancements.md): NEVER modify."
P="$P 3. CONTENT (architecture.md, prd.md, infra.md, backend.md, frontend.md, data-model.md, security.md, tests.md, changelog.yaml, handoff.yaml, settings.local.json): NEVER modify."
P="$P 4. claude.md: MERGE new sections only. Preserve all existing content."
[ -n "$DIFFS" ]   && P="$P DIFFS: $DIFFS"
[ -n "$ADDS" ]    && P="$P NEW FILES: $ADDS Copy from $STAGING_DIR to $TARGET_DIR/.claude/"
[ -n "$ORPHANS" ] && P="$P ORPHANED FILES: $ORPHANS These may be old kit artifacts. Ask before deleting files you're not certain about."
[ -n "$CTX" ]     && P="$P USER CONTEXT: $CTX"
if [ -n "$STACK" ]; then
    P="$P PROJECT STACK: $STACK"
    P="$P Adapt templates to project stack: add MCP tools to agent tool lists, add framework-specific patterns, preserve custom permissions."
fi
P="$P"
P="$P PROCEDURE:"
P="$P 1. For each 'update' action: copy the staged template version to the project. These are files where the template is authoritative."
P="$P    For each 'merge' action: the project version has substantial customizations. Read BOTH versions."
P="$P    Add any sections/content from the template that the project is missing."
P="$P    PRESERVE all project-specific sections, custom tasks, project-specific commands, and domain knowledge."
P="$P    The project version is the base — enrich it with template improvements, do NOT replace it."
P="$P 2. For new files: copy from staging."
P="$P 3. For claude.md: merge new sections, preserve existing content."
P="$P 4. For .github/PULL_REQUEST_TEMPLATE.md: copy to project root."
P="$P 5. Summarize: what was updated, added, merged, what customizations were preserved."
P="$P 6. After applying all changes:"
P="$P    a. Create a bead for the update: bd create 'Update kit files to $KIT_VERSION' --type chore"
P="$P    b. Add a comment with the summary: bd comments add <id> 'Updated N files, added N, merged claude.md. Kit version: $KIT_VERSION'"
P="$P    c. Close it: bd close <id>"
P="$P    d. Stage and commit all changes: git add .claude/ .github/ && git commit -m 'chore: update kit files to $KIT_VERSION'"
P="$P    e. Tell the user to run /wrapup to push, update changelog, and write the handoff."
P="$P User retro findings take precedence over kit defaults. If unsure whether content is a customization or stale, ask."
P="$P Some changes include USER INSTRUCTION comments from the interactive review. Follow these instructions exactly —"
P="$P they are the user's specific guidance for how to handle that file (e.g., 'keep Playwright tools', 'only update output format')."

# Launch
cd "$TARGET_DIR"

CLAUDE_ARGS=()
[ "$DANGEROUS" = true ] && CLAUDE_ARGS+=("--dangerously-skip-permissions")

echo ""
[ "$DANGEROUS" = true ] && printf "%b\n" "${RED}${BOLD}=== DANGEROUS MODE ===${NC}" && echo ""
printf "%b\n" "${BOLD}Launching Claude to apply $TOTAL updates...${NC}"
echo ""

echo "$P" | claude "${CLAUDE_ARGS[@]}"
echo ""
