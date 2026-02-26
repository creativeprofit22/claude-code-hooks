#!/bin/bash
# Protected Files Guard — blocks edits to sensitive files
# PreToolUse hook for Edit|Write tools
# Cross-platform: Linux, macOS, WSL2

INPUT=$(cat)
TOOL=$(echo "$INPUT" | jq -r '.tool_name // empty')

# Only check Edit and Write tools
if [[ "$TOOL" != "Edit" && "$TOOL" != "Write" ]]; then
  exit 0
fi

FILE=$(echo "$INPUT" | jq -r '.tool_input.file_path // empty')

if [[ -z "$FILE" ]]; then
  exit 0
fi

BASENAME=$(basename "$FILE")
DIRPATH=$(dirname "$FILE")

block() {
  echo "BLOCKED by protect-files: $1" >&2
  exit 2
}

# --- .env files (secrets) ---
if [[ "$BASENAME" == .env* ]]; then
  block "Editing $BASENAME — contains secrets. Ask the user to confirm first."
fi

# --- Lock files (dependency integrity) ---
if [[ "$BASENAME" == *.lock || "$BASENAME" == "package-lock.json" || "$BASENAME" == "bun.lockb" || "$BASENAME" == "yarn.lock" || "$BASENAME" == "pnpm-lock.yaml" || "$BASENAME" == "Cargo.lock" || "$BASENAME" == "Gemfile.lock" || "$BASENAME" == "composer.lock" || "$BASENAME" == "poetry.lock" ]]; then
  block "Editing lockfile $BASENAME — these are auto-generated. Run the package manager instead."
fi

# --- CI/CD configs ---
if [[ "$FILE" == */.github/workflows/* ]]; then
  block "Editing CI/CD workflow $BASENAME — ask the user to confirm first."
fi

# --- SSH/GPG keys ---
if [[ "$FILE" == */.ssh/* || "$FILE" == */.gnupg/* ]]; then
  block "Editing SSH/GPG key material — never touch these."
fi

# --- System config (Linux + macOS) ---
if [[ "$FILE" == /etc/* || "$FILE" == /boot/* || "$FILE" == /Library/* || "$FILE" == /System/* ]]; then
  block "Editing system configuration file — ask the user to confirm first."
fi

# --- macOS Keychain ---
if [[ "$BASENAME" == *.keychain* || "$BASENAME" == *.keychain-db ]]; then
  block "Editing macOS Keychain file — never touch these."
fi

# --- Credentials files ---
if [[ "$BASENAME" == "credentials.json" || "$BASENAME" == "secrets.json" || "$BASENAME" == "service-account.json" || "$BASENAME" == *"_rsa"* || "$BASENAME" == *"_key"* || "$BASENAME" == "id_ed25519" || "$BASENAME" == "id_rsa" ]]; then
  block "Editing credential/key file $BASENAME — contains secrets."
fi

# All clear
exit 0
