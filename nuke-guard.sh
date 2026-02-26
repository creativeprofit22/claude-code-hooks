#!/bin/bash
# Nuke Guard — blocks destructive commands before they execute
# PreToolUse hook for Bash tool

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
if echo "$CMD" | grep -qP ':\(\)\s*\{.*:\|:.*&.*\}\s*;'; then
  block "Fork bomb detected"
fi

# --- Disk formatting / overwriting ---
if echo "$CMD" | grep -qiP '\bmkfs\b'; then
  block "Filesystem formatting command (mkfs)"
fi

if echo "$CMD" | grep -qiP '\bdd\b.*\bof=/dev/'; then
  block "Direct disk write (dd to device)"
fi

# --- rm with force+recursive outside project ---
if echo "$CMD" | grep -qP '\brm\b.*-[a-zA-Z]*r[a-zA-Z]*f|rm\b.*-[a-zA-Z]*f[a-zA-Z]*r'; then
  # Block rm -rf / or rm -rf /*
  if echo "$CMD" | grep -qP '\brm\s+(-[a-zA-Z]*\s+)*(/|/\*)(\s|$)'; then
    block "Attempted to rm -rf root filesystem"
  fi

  # Block rm -rf ~ or $HOME or /home/username
  if echo "$CMD" | grep -qP '\brm\s+(-[a-zA-Z]*\s+)*(~|\$HOME|\$\{HOME\}|/home/\w+)(\s|/?\s*$|/\*\s*$)'; then
    block "Attempted to rm -rf home directory"
  fi

  # Block rm -rf on mount points / drives
  if echo "$CMD" | grep -qP '\brm\s+(-[a-zA-Z]*\s+)*/mnt/[a-zA-Z](\s|/?\s*$|/\*\s*$)'; then
    block "Attempted to rm -rf an entire mounted drive"
  fi

  # Block --no-preserve-root
  if echo "$CMD" | grep -qP -- '--no-preserve-root'; then
    block "Used --no-preserve-root flag"
  fi
fi

# --- Standalone dangerous rm targets (even without -rf flags) ---
if echo "$CMD" | grep -qP -- '\brm\s+.*--no-preserve-root'; then
  block "Used --no-preserve-root flag"
fi

# --- Dangerous git operations outside a repo context ---
if echo "$CMD" | grep -qP '\bgit\s+clean\s+.*-[a-zA-Z]*f[a-zA-Z]*d|\bgit\s+clean\s+.*-[a-zA-Z]*d[a-zA-Z]*f'; then
  # git clean -fd or -fdx — only block if it looks like it's targeting outside current dir
  if echo "$CMD" | grep -qP '\bgit\s+(-C\s+\S+\s+)?clean\s+.*-[a-zA-Z]*f'; then
    # Allow within project (git clean in cwd is fine), block if -C points somewhere scary
    if echo "$CMD" | grep -qP '\bgit\s+-C\s+(/|~|\$HOME|/home/reaver47|/mnt/[a-zA-Z])\s'; then
      block "git clean -fd targeting a dangerous path"
    fi
  fi
fi

# --- chmod/chown on system dirs ---
if echo "$CMD" | grep -qP '\b(chmod|chown)\s+.*-[a-zA-Z]*R.*\s+(/|/etc|/usr|/var|/boot|/sys|/proc)(\s|$)'; then
  block "Recursive permission change on system directory"
fi

# --- Wiping partition tables ---
if echo "$CMD" | grep -qiP '\b(fdisk|parted|gdisk|sgdisk)\b.*(/dev/)'; then
  block "Partition table modification"
fi

# --- Shutdown/reboot ---
if echo "$CMD" | grep -qP '\b(shutdown|reboot|halt|poweroff|init\s+[06])\b'; then
  block "System shutdown/reboot command"
fi

# All clear
exit 0
