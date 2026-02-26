#!/bin/bash
# Nuke Guard — blocks destructive commands before they execute
# PreToolUse hook for Bash tool
# Cross-platform: Linux, macOS, WSL2

INPUT=$(cat)
TOOL=$(echo "$INPUT" | jq -r '.tool_name // empty')

# Only check Bash commands
if [[ "$TOOL" != "Bash" ]]; then
  exit 0
fi

CMD=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

if [[ -z "$CMD" ]]; then
  exit 0
fi

block() {
  echo "BLOCKED by nuke-guard: $1" >&2
  exit 2
}

# --- Fork bombs ---
if [[ "$CMD" =~ :\(\)[[:space:]]*\{.*:\|:.*\&.*\}\; ]]; then
  block "Fork bomb detected"
fi

# --- Disk formatting / overwriting ---
if [[ "$CMD" =~ (^|[^a-zA-Z])mkfs($|[^a-zA-Z]) ]]; then
  block "Filesystem formatting command (mkfs)"
fi

if [[ "$CMD" =~ (^|[^a-zA-Z])dd[[:space:]].*of=/dev/ ]]; then
  block "Direct disk write (dd to device)"
fi

# --- rm with force+recursive ---
if [[ "$CMD" =~ (^|[^a-zA-Z])rm[[:space:]]+-[a-zA-Z]*r[a-zA-Z]*f || "$CMD" =~ (^|[^a-zA-Z])rm[[:space:]]+-[a-zA-Z]*f[a-zA-Z]*r ]]; then

  # Block rm -rf / or rm -rf /*
  if [[ "$CMD" =~ rm[[:space:]]+(-[a-zA-Z]+[[:space:]]+)*(\/|\/*)[[:space:]]*$ ]] || \
     [[ "$CMD" =~ rm[[:space:]]+(-[a-zA-Z]+[[:space:]]+)*\/\* ]]; then
    block "Attempted to rm -rf root filesystem"
  fi

  # Block rm -rf ~ or $HOME or /home/<user> or /Users/<user> (macOS)
  if [[ "$CMD" =~ rm[[:space:]]+(-[a-zA-Z]+[[:space:]]+)*(~|\$HOME|\$\{HOME\}|/home/[a-zA-Z0-9_]+|/Users/[a-zA-Z0-9_]+)([[:space:]]|/?[[:space:]]*$|/\*) ]]; then
    block "Attempted to rm -rf home directory"
  fi

  # Block rm -rf on mount points / drives (WSL: /mnt/X, macOS: /Volumes/Name)
  if [[ "$CMD" =~ rm[[:space:]]+(-[a-zA-Z]+[[:space:]]+)*(/mnt/[a-zA-Z]|/Volumes/[a-zA-Z][a-zA-Z0-9_-]*)([[:space:]]|/?[[:space:]]*$|/\*) ]]; then
    block "Attempted to rm -rf an entire mounted drive"
  fi

  # Block --no-preserve-root
  if [[ "$CMD" =~ --no-preserve-root ]]; then
    block "Used --no-preserve-root flag"
  fi
fi

# --- Standalone --no-preserve-root (even without -rf) ---
if [[ "$CMD" =~ (^|[^a-zA-Z])rm[[:space:]].*--no-preserve-root ]]; then
  block "Used --no-preserve-root flag"
fi

# --- Dangerous git operations outside a repo context ---
if [[ "$CMD" =~ (^|[^a-zA-Z])git[[:space:]]+clean[[:space:]]+-[a-zA-Z]*f[a-zA-Z]*d ]] || \
   [[ "$CMD" =~ (^|[^a-zA-Z])git[[:space:]]+clean[[:space:]]+-[a-zA-Z]*d[a-zA-Z]*f ]]; then
  # Block if -C points somewhere scary
  if [[ "$CMD" =~ git[[:space:]]+-C[[:space:]]+(\/|~|\$HOME|/home/[a-zA-Z]|/Users/[a-zA-Z]|/mnt/[a-zA-Z]|/Volumes/[a-zA-Z]) ]]; then
    block "git clean -fd targeting a dangerous path"
  fi
fi

# --- chmod/chown on system dirs ---
if [[ "$CMD" =~ (chmod|chown)[[:space:]]+-[a-zA-Z]*R.*[[:space:]]+(\/|/etc|/usr|/var|/boot|/sys|/proc|/System|/Library)([[:space:]]|$) ]]; then
  block "Recursive permission change on system directory"
fi

# --- Wiping partition tables ---
if [[ "$CMD" =~ (fdisk|parted|gdisk|sgdisk|diskutil)[[:space:]].*(/dev/|/disk) ]]; then
  block "Partition table modification"
fi

# --- Shutdown/reboot ---
if [[ "$CMD" =~ (^|[^a-zA-Z])(shutdown|reboot|halt|poweroff)([[:space:]]|$) ]] || \
   [[ "$CMD" =~ (^|[^a-zA-Z])init[[:space:]]+[06]($|[^0-9]) ]]; then
  block "System shutdown/reboot command"
fi

# All clear
exit 0
