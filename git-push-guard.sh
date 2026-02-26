#!/bin/bash
# Git Push Guard — blocks force-pushes to main/master
# PreToolUse hook for Bash tool
# Cross-platform: Linux, macOS, WSL2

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
if [[ ! "$CMD" =~ git[[:space:]]+push ]]; then
  exit 0
fi

# Check for force-push flags anywhere in the command
IS_FORCE=false
if [[ "$CMD" =~ (--force-with-lease|--force|-f)(\ |$) ]]; then
  IS_FORCE=true
fi

if [[ "$IS_FORCE" == true ]]; then
  # Check if main or master is mentioned
  if [[ "$CMD" =~ [[:space:]](main|master)($|[[:space:]]|:) ]]; then
    block "Force-push to main/master is blocked. This rewrites shared history."
  fi

  # Strip flags to find positional args (remote + branch)
  # Remove "git push", then remove all --flag and -x style flags
  POSITIONAL=$(echo "$CMD" | sed 's/git[[:space:]]*push//; s/--[a-zA-Z][a-zA-Z-]*//g; s/[[:space:]]-[a-zA-Z]//g' | xargs)
  ARG_COUNT=$(echo "$POSITIONAL" | wc -w)

  # If fewer than 2 positional args (remote + branch), block — could default to main
  if [[ $ARG_COUNT -lt 2 ]]; then
    block "Force-push without explicit branch — could hit main/master. Specify the branch explicitly."
  fi
fi

# Block push --delete on main/master
if [[ "$CMD" =~ git[[:space:]]+push.*--delete.*[[:space:]](main|master)($|[[:space:]]) ]]; then
  block "Deleting remote main/master branch is blocked."
fi

# All clear
exit 0
