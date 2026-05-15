#!/bin/bash
# =============================================================================
# statusline.sh — Default Claude Code status line
# =============================================================================
#
# Persistent status bar showing model, reasoning effort, context usage with
# autocompact-aware warnings, and a token breakdown.
#
# Example output:
#   Opus 4.7 | high | Used: 143k/200k | 6% until compact | in:0k cache:143k out:0k
#
# Install:
#   1. Copy to ~/.claude/statusline.sh   (or anywhere readable + executable)
#   2. chmod +x ~/.claude/statusline.sh
#   3. Add to ~/.claude/settings.json:
#        { "statusLine": { "type": "command",
#                          "command": "~/.claude/statusline.sh",
#                          "padding": 0 } }
#   4. Restart Claude Code.
#
# Uninstall:
#   1. rm ~/.claude/statusline.sh
#   2. Remove the "statusLine" block from ~/.claude/settings.json
#
# Requires: jq, awk, bash. See docs/statusline-guide.md for details.
# =============================================================================

input=$(cat)

# Parse JSON values
MODEL=$(echo "$input" | jq -r '.model.display_name // "Unknown"')
CONTEXT_SIZE=$(echo "$input" | jq -r '.context_window.context_window_size // 0')
USAGE=$(echo "$input" | jq '.context_window.current_usage // null')
# effort.level is absent when the current model does not support reasoning effort
EFFORT=$(echo "$input" | jq -r '.effort.level // ""')

# ANSI color codes
RESET="\033[0m"
DIM="\033[2m"
BOLD="\033[1m"
GREEN="\033[32m"
YELLOW="\033[33m"
RED="\033[31m"
CYAN="\033[36m"
MAGENTA="\033[35m"

# HARDCODED: Autocompact buffer percentage (not exposed in statusLine JSON).
# Claude Code reserves ~22.5% of context window as autocompact buffer.
# Verify periodically by running /context and checking the buffer %.
AUTOCOMPACT_BUFFER_PERCENT=22.5

# Map effort level → color. Higher effort = warmer color so cost is glanceable.
effort_color() {
    case "$1" in
        low)    printf "%b" "${DIM}" ;;
        medium) printf "%b" "${CYAN}" ;;
        high)   printf "%b" "${YELLOW}" ;;
        xhigh)  printf "%b" "${MAGENTA}" ;;
        max)    printf "%b" "${RED}${BOLD}" ;;
        *)      printf "%b" "${DIM}" ;;
    esac
}

if [ "$USAGE" != "null" ] && [ "$CONTEXT_SIZE" != "0" ]; then
    # Extract token breakdown
    INPUT=$(echo "$USAGE" | jq '.input_tokens // 0')
    CACHE_CREATE=$(echo "$USAGE" | jq '.cache_creation_input_tokens // 0')
    CACHE_READ=$(echo "$USAGE" | jq '.cache_read_input_tokens // 0')
    OUTPUT=$(echo "$USAGE" | jq '.output_tokens // 0')

    # Calculate totals
    CURRENT=$((INPUT + CACHE_CREATE + CACHE_READ))
    TOTAL_K=$((CONTEXT_SIZE / 1000))
    CURRENT_K=$((CURRENT / 1000))

    # Calculate usable capacity (context minus autocompact buffer)
    USABLE_CAPACITY=$(awk "BEGIN {printf \"%.0f\", $CONTEXT_SIZE * (100 - $AUTOCOMPACT_BUFFER_PERCENT) / 100}")
    FREE_UNTIL_COMPACT=$((USABLE_CAPACITY - CURRENT))
    if [ "$FREE_UNTIL_COMPACT" -lt 0 ]; then
        FREE_UNTIL_COMPACT=0
    fi
    PERCENT_UNTIL_COMPACT=$((FREE_UNTIL_COMPACT * 100 / USABLE_CAPACITY))

    # Choose color based on % until autocompact
    if [ "$PERCENT_UNTIL_COMPACT" -lt 20 ]; then
        FREE_COLOR="${RED}${BOLD}"
    elif [ "$PERCENT_UNTIL_COMPACT" -lt 40 ]; then
        FREE_COLOR="${YELLOW}"
    else
        FREE_COLOR="${GREEN}"
    fi

    # Format: Model | [effort] | Used/Total | % until compact | Breakdown
    printf "${DIM}${CYAN}%s${RESET} ${DIM}|${RESET} " "$MODEL"
    if [ -n "$EFFORT" ]; then
        printf "%b%s${RESET} ${DIM}|${RESET} " "$(effort_color "$EFFORT")" "$EFFORT"
    fi
    printf "${DIM}Used:${RESET} %dk/%dk " "$CURRENT_K" "$TOTAL_K"
    printf "${DIM}|${RESET} ${FREE_COLOR}%d%% until compact${RESET} " "$PERCENT_UNTIL_COMPACT"
    printf "${DIM}| in:%dk cache:%dk out:%dk${RESET}" "$((INPUT/1000))" "$(((CACHE_CREATE+CACHE_READ)/1000))" "$((OUTPUT/1000))"
else
    printf "${DIM}${CYAN}%s${RESET}" "$MODEL"
    if [ -n "$EFFORT" ]; then
        printf " ${DIM}|${RESET} %b%s${RESET}" "$(effort_color "$EFFORT")" "$EFFORT"
    fi
    printf " ${DIM}| Context: Ready${RESET}"
fi
