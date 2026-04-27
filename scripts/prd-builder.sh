#!/bin/bash
# =============================================================================
# prd-builder.sh — Guided Q&A that produces a project plan markdown
# (default: ./plan.md) for `bootstrap.sh --use-plan`. Not a PRD generator —
# that's `prd.md` in the templates, populated during/after bootstrap.
# =============================================================================
#
# Usage:
#   ./prd-builder.sh [options]
#
# Options:
#   --output <path>       Output file path (default: ./plan.md)
#   --dangerous           Skip Claude Code permission prompts
#   --dry-run             Show what would happen without running Claude
#
# Examples:
#   ./prd-builder.sh                           # Interactive, saves to ./plan.md
#   ./prd-builder.sh --output ~/my-project.md  # Custom output path
#   ./prd-builder.sh --dangerous               # No permission prompts
#
# After building the plan, use it with bootstrap:
#   ./bootstrap.sh --use-plan plan.md --tier builder
#
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
OUTPUT_FILE="./plan.md"
DANGEROUS=false
DRY_RUN=false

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

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --output|-o)
            OUTPUT_FILE="$2"
            shift 2 ;;
        --dangerous)
            DANGEROUS=true
            shift ;;
        --dry-run)
            DRY_RUN=true
            shift ;;
        -h|--help)
            cat <<'EOF'
Usage:
  ./prd-builder.sh [options]

Options:
  --output <path>       Output file path (default: ./plan.md)
  --dangerous           Skip Claude Code permission prompts
  --dry-run             Show what would happen without running Claude

Examples:
  ./prd-builder.sh                           # Interactive, saves to ./plan.md
  ./prd-builder.sh --output ~/my-project.md  # Custom output path
  ./prd-builder.sh --dangerous               # No permission prompts

After building the plan, use it with bootstrap:
  ./bootstrap.sh --use-plan plan.md --tier builder
EOF
            exit 0 ;;
        *)
            fail "Unknown option: $1. Run with --help for usage." ;;
    esac
done

# Check prerequisites
command -v claude >/dev/null 2>&1 || fail "Claude Code is not installed. Run: curl -fsSL https://claude.ai/install.sh | bash"

echo ""
printf "${BOLD}Product Requirements Builder${NC}\n"
printf "${CYAN}Guided conversation to define what you want to build.${NC}\n"
printf "Output will be saved to: ${GREEN}${OUTPUT_FILE}${NC}\n"
echo ""

# Build the prompt
PROMPT="You are a friendly, knowledgeable product discovery expert."
PROMPT="$PROMPT Your tone is enthusiastic, clear, collaborative, and informal. Speak in plain English."
PROMPT="$PROMPT"
PROMPT="$PROMPT Walk me through a structured conversation to define the product I want to build."
PROMPT="$PROMPT Ask questions ONE AT A TIME. Wait for my answer before moving on."
PROMPT="$PROMPT If my answer is vague, help me refine it with follow-up questions."
PROMPT="$PROMPT"
PROMPT="$PROMPT Follow this sequence:"
PROMPT="$PROMPT"
PROMPT="$PROMPT PHASE 1 — The Big Picture:"
PROMPT="$PROMPT 1. What are you building? (Get a project name and one-sentence summary)"
PROMPT="$PROMPT 2. Who is this for? (Target users — be specific about their needs and pain points)"
PROMPT="$PROMPT 3. What problem does this solve? (The pain point or opportunity)"
PROMPT="$PROMPT 4. What will this NOT do? (Scope boundaries — this prevents creep later. Push for at least 2-3 exclusions.)"
PROMPT="$PROMPT"
PROMPT="$PROMPT PHASE 2 — The Features:"
PROMPT="$PROMPT 5. What are the main things a user can do? (Walk through core workflows one at a time)"
PROMPT="$PROMPT 6. For each feature: who uses it, what action they take, and what goal they achieve"
PROMPT="$PROMPT 7. Help me break vague ideas into concrete user stories (As a [user], I want [action] so that [goal])"
PROMPT="$PROMPT 8. Name each feature with a short identifier (e.g., auth, upload, dashboard)"
PROMPT="$PROMPT 9. Ask: Is there anything else, or is this the core set for v1?"
PROMPT="$PROMPT"
PROMPT="$PROMPT PHASE 3 — The Look and Feel:"
PROMPT="$PROMPT 10. What is the overall vibe? (Modern, minimal, playful, professional, dark, etc.)"
PROMPT="$PROMPT 11. What are the key screens or views a user would see?"
PROMPT="$PROMPT 12. Any specific UI elements that matter? (Skip if they do not have strong opinions)"
PROMPT="$PROMPT"
PROMPT="$PROMPT PHASE 4 — Technical Foundation:"
PROMPT="$PROMPT 13. What language/framework are you thinking? (Or suggest based on what was described)"
PROMPT="$PROMPT 14. How will users access it? (Web app, CLI, mobile, API, desktop)"
PROMPT="$PROMPT 15. Any external services or integrations? (Auth provider, database, APIs, cloud services)"
PROMPT="$PROMPT 16. How will data be stored? (Database type, file storage, cloud service)"
PROMPT="$PROMPT 17. Any security considerations? (Auth method, data sensitivity, compliance)"
PROMPT="$PROMPT"
PROMPT="$PROMPT PHASE 5 — Scope and Phasing:"
PROMPT="$PROMPT 18. If this is too big for one pass, what is the minimum viable version?"
PROMPT="$PROMPT 19. What features are Phase 1 vs Phase 2 vs future?"
PROMPT="$PROMPT 20. Any hard constraints? (Timeline, budget, platform, team size)"
PROMPT="$PROMPT"
PROMPT="$PROMPT After gathering all answers, produce a SINGLE markdown document saved to ${OUTPUT_FILE} with these sections:"
PROMPT="$PROMPT"
PROMPT="$PROMPT # [Project Name] — Product Plan"
PROMPT="$PROMPT"
PROMPT="$PROMPT ## 1. The Big Picture"
PROMPT="$PROMPT - Project Name, One-Sentence Summary, Target Users, Exclusions"
PROMPT="$PROMPT"
PROMPT="$PROMPT ## 2. Features"
PROMPT="$PROMPT - User stories in 'As a [user], I want [action] so that [goal]' format"
PROMPT="$PROMPT - Each story has a feature_name identifier"
PROMPT="$PROMPT - Grouped by phase if applicable"
PROMPT="$PROMPT"
PROMPT="$PROMPT ## 3. Look and Feel"
PROMPT="$PROMPT - Overall style, key screens, UI notes"
PROMPT="$PROMPT"
PROMPT="$PROMPT ## 4. Technical Foundation"
PROMPT="$PROMPT - Language, framework, platform, data storage, external services, security approach"
PROMPT="$PROMPT"
PROMPT="$PROMPT ## 5. Phases"
PROMPT="$PROMPT - Phase 1 (MVP): features list"
PROMPT="$PROMPT - Phase 2: features list"
PROMPT="$PROMPT - Future: features list"
PROMPT="$PROMPT"
PROMPT="$PROMPT ## 6. Constraints"
PROMPT="$PROMPT - Timeline, team, platform, budget, or other hard constraints"
PROMPT="$PROMPT"
PROMPT="$PROMPT After saving the file, tell the user:"
PROMPT="$PROMPT 'Your plan has been saved to ${OUTPUT_FILE}. Review and edit it, then run:"
PROMPT="$PROMPT   ./scripts/bootstrap.sh --use-plan ${OUTPUT_FILE} --tier <starter|builder|scale>'"

if [ "$DRY_RUN" = true ]; then
    printf "${YELLOW}${BOLD}=== DRY RUN ===${NC}\n"
    echo "Would launch Claude Code with a guided PRD-building conversation."
    echo "Output would be saved to: $OUTPUT_FILE"
    echo ""
    echo "Prompt summary:"
    echo "  - 5 phases: Big Picture, Features, Look & Feel, Technical Foundation, Scope"
    echo "  - ~20 questions asked one at a time"
    echo "  - Output: structured markdown plan with user stories, phases, constraints"
    exit 0
fi

if [ "$DANGEROUS" = true ]; then
    printf "${RED}${BOLD}=== DANGEROUS MODE ===${NC}\n"
    printf "All permission prompts will be bypassed.\n"
    echo ""
fi

printf "${BOLD}Starting product discovery conversation...${NC}\n"
echo ""

CLAUDE_ARGS=()
if [ "$DANGEROUS" = true ]; then
    CLAUDE_ARGS+=("--dangerously-skip-permissions")
fi

claude "${CLAUDE_ARGS[@]}" "$PROMPT"
