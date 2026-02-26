#!/bin/bash
# Git Push Guard — blocks force-pushes to main/master
# PreToolUse hook for Bash tool

INPUT=$(cat)
TOOL=$(echo "$INPUT" | jq -r '.tool_name // empty')

if [[ "$TOOL" != "Bash" ]]; then
  exit 0
fi

CMD=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

if [[ -z "$CMD" ]]; then
  exit 0
fi

block() {
  echo "BLOCKED by git-push-guard: $1" >&2
  exit 2
}

# Only care about git push commands
if ! echo "$CMD" | grep -qP '\bgit\s+push\b'; then
  exit 0
fi

# Block force-push flags
if echo "$CMD" | grep -qP '\bgit\s+push\b.*(\s--force\b|\s-f\b|\s--force-with-lease\b)'; then
  # Check if targeting main or master
  if echo "$CMD" | grep -qP '\bgit\s+push\b.*\b(main|master)\b'; then
    block "Force-push to main/master is blocked. This rewrites shared history."
  fi

  # If no branch specified, it might default to current — warn but allow
  # (the user's current branch might be main)
  if ! echo "$CMD" | grep -qP '\bgit\s+push\s+\S+\s+\S+'; then
    block "Force-push without explicit branch — could hit main/master. Specify the branch explicitly."
  fi
fi

# Block push --delete on main/master
if echo "$CMD" | grep -qP '\bgit\s+push\b.*--delete\b.*\b(main|master)\b'; then
  block "Deleting remote main/master branch is blocked."
fi

# All clear
exit 0
