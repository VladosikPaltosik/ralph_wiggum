#!/bin/bash
# Ralph Wiggum - Long-running AI agent loop
# Usage: ./ralph.sh [--sandbox <name>] [max_iterations]

set -e

# Parse arguments
MAX_ITERATIONS=10
SANDBOX_NAME=""

while [[ $# -gt 0 ]]; do
  case $1 in
    --sandbox)
      SANDBOX_NAME="$2"
      shift 2
      ;;
    --sandbox=*)
      SANDBOX_NAME="${1#*=}"
      shift
      ;;
    *)
      # Assume it's max_iterations if it's a number
      if [[ "$1" =~ ^[0-9]+$ ]]; then
        MAX_ITERATIONS="$1"
      fi
      shift
      ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PRD_FILE="$SCRIPT_DIR/prd.json"
PROGRESS_FILE="$SCRIPT_DIR/progress.txt"
ARCHIVE_DIR="$SCRIPT_DIR/archive"
LAST_BRANCH_FILE="$SCRIPT_DIR/.last-branch"

# Archive previous run if branch changed
if [ -f "$PRD_FILE" ] && [ -f "$LAST_BRANCH_FILE" ]; then
  CURRENT_BRANCH=$(jq -r '.branchName // empty' "$PRD_FILE" 2>/dev/null || echo "")
  LAST_BRANCH=$(cat "$LAST_BRANCH_FILE" 2>/dev/null || echo "")

  if [ -n "$CURRENT_BRANCH" ] && [ -n "$LAST_BRANCH" ] && [ "$CURRENT_BRANCH" != "$LAST_BRANCH" ]; then
    # Archive the previous run
    DATE=$(date +%Y-%m-%d)
    # Strip "ralph/" prefix from branch name for folder
    FOLDER_NAME=$(echo "$LAST_BRANCH" | sed 's|^ralph/||')
    ARCHIVE_FOLDER="$ARCHIVE_DIR/$DATE-$FOLDER_NAME"

    echo "Archiving previous run: $LAST_BRANCH"
    mkdir -p "$ARCHIVE_FOLDER"
    [ -f "$PRD_FILE" ] && cp "$PRD_FILE" "$ARCHIVE_FOLDER/"
    [ -f "$PROGRESS_FILE" ] && cp "$PROGRESS_FILE" "$ARCHIVE_FOLDER/"
    echo "   Archived to: $ARCHIVE_FOLDER"

    # Reset progress file for new run
    echo "# Ralph Progress Log" > "$PROGRESS_FILE"
    echo "Started: $(date)" >> "$PROGRESS_FILE"
    echo "---" >> "$PROGRESS_FILE"
  fi
fi

# Track current branch
if [ -f "$PRD_FILE" ]; then
  CURRENT_BRANCH=$(jq -r '.branchName // empty' "$PRD_FILE" 2>/dev/null || echo "")
  if [ -n "$CURRENT_BRANCH" ]; then
    echo "$CURRENT_BRANCH" > "$LAST_BRANCH_FILE"
  fi
fi

# Initialize progress file if it doesn't exist
if [ ! -f "$PROGRESS_FILE" ]; then
  echo "# Ralph Progress Log" > "$PROGRESS_FILE"
  echo "Started: $(date)" >> "$PROGRESS_FILE"
  echo "---" >> "$PROGRESS_FILE"
fi

echo "Starting Ralph - Max iterations: $MAX_ITERATIONS${SANDBOX_NAME:+ - Sandbox: $SANDBOX_NAME}"

for i in $(seq 1 $MAX_ITERATIONS); do
  echo ""
  echo "==============================================================="
  echo "  Ralph Iteration $i of $MAX_ITERATIONS "
  echo "==============================================================="

  # Claude Code: use --dangerously-skip-permissions for autonomous operation, --print for output
  # Write combined prompt to a temp file so it works reliably with sandbox stdin
  PROMPT_TMP=$(mktemp)
  {
    cat "$SCRIPT_DIR/CLAUDE.md"
    echo ""
    echo "---"
    echo "## Current prd.json"
    echo '```json'
    cat "$SCRIPT_DIR/prd.json"
    echo '```'
    echo ""
    echo "## Current progress.txt"
    echo '```'
    cat "$SCRIPT_DIR/progress.txt"
    echo '```'
  } > "$PROMPT_TMP"
  echo "[DEBUG] Prompt size: $(wc -c < "$PROMPT_TMP") bytes"

  # macOS has gtimeout (brew install coreutils); fall back to no timeout if unavailable
  TIMEOUT_CMD=""
  if command -v gtimeout &>/dev/null; then
    TIMEOUT_CMD="gtimeout 300"
  elif command -v timeout &>/dev/null; then
    TIMEOUT_CMD="timeout 300"
  else
    echo "[DEBUG] WARNING: no timeout command found, claude may hang indefinitely"
  fi

  echo "[DEBUG] Running claude in docker sandbox: $SANDBOX_NAME"
  OUTPUT=$($TIMEOUT_CMD claude docker sandbox run "$SANDBOX_NAME" --dangerously-skip-permissions --print < "$PROMPT_TMP" 2>&1 | tee /dev/stderr) || true
  echo "[DEBUG] claude sandbox exited with status: $?"
  rm -f "$PROMPT_TMP"

  if echo "$OUTPUT" | grep -q "<promise>COMPLETE</promise>"; then
    echo ""
    echo "Ralph completed all tasks!"
    echo "Completed at iteration $i of $MAX_ITERATIONS"
    exit 0
  fi

  echo "Iteration $i complete. Continuing..."
  sleep 2
done

echo ""
echo "Ralph reached max iterations ($MAX_ITERATIONS) without completing all tasks."
echo "Check $PROGRESS_FILE for status."
exit 1
