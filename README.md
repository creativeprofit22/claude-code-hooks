# Claude Code Safety Hooks

A set of plug-and-play safety hooks for [Claude Code](https://claude.ai/code) — Anthropic's CLI that lets Claude write and run code directly on your machine. Works on **Linux, macOS, and WSL2** out of the box.

That last part is the key bit. **Directly on your machine.** Real bash. Real file operations. Real `rm`.

These hooks act as a safety net between Claude and your filesystem. They catch destructive commands *before* they execute — not after. Think of them as guardrails on a mountain road. You probably won't need them. But when you do, you'll be very glad they're there.

---

## What's in the box

| Hook | What it does |
|------|-------------|
| **[nuke-guard.sh](#nuke-guard)** | Blocks commands that would delete your home folder, wipe drives, format disks, or shut down your machine |
| **[protect-files.sh](#protected-files)** | Stops Claude from editing `.env` files, lockfiles, SSH keys, CI configs, and other sensitive files |
| **[git-push-guard.sh](#git-push-guard)** | Prevents force-pushes to `main`/`master` and blocks deletion of those branches |
| **[notify.sh](#desktop-notifications)** | Sends you a desktop notification when Claude is waiting for your input |
| **[compact-reinject.sh](#compaction-reinject)** | Re-injects your critical project rules when Claude's context gets compacted |

Every hook has been tested. Every hook runs in milliseconds. You won't notice they're there until they save you.

---

## Wait, what are hooks?

If you're new to Claude Code hooks — they're shell scripts that run automatically at specific moments during a Claude Code session. You don't call them. Claude doesn't choose to run them. They just *fire* when the right event happens.

For example:
- **Before Claude runs a bash command** → `PreToolUse` fires → your hook can inspect the command and block it
- **After Claude edits a file** → `PostToolUse` fires → your hook can auto-format it
- **When Claude needs your input** → `Notification` fires → your hook can ping you
- **When context gets compacted** → `SessionStart` (with `compact` matcher) fires → your hook can re-inject rules

The hooks in this repo use two events:
- `PreToolUse` — runs *before* a tool executes. If the hook exits with code `2`, the command is **blocked** and Claude gets an error message explaining why.
- `Notification` — runs when Claude is waiting for you.
- `SessionStart` — runs when a session starts or resumes (including after compaction).

Full docs: [Claude Code Hooks Reference](https://docs.anthropic.com/en/docs/claude-code/hooks)

---

## Installation

### Quick install (copy-paste this)

```bash
# Create the hooks directory
mkdir -p ~/.claude/hooks

# Clone the repo and copy the scripts
git clone https://github.com/creativeprofit22/claude-code-hooks.git /tmp/cc-hooks
cp /tmp/cc-hooks/*.sh ~/.claude/hooks/
cp /tmp/cc-hooks/critical-rules.example.md ~/.claude/hooks/critical-rules.md
chmod +x ~/.claude/hooks/*.sh

# Clean up
rm -rf /tmp/cc-hooks
```

### Wire them into your settings

Open `~/.claude/settings.json` and merge in the hooks config. If you don't have a settings file yet, copy `settings.example.json` to get started:

```bash
cp /tmp/cc-hooks/settings.example.json ~/.claude/settings.json
```

If you already have a settings file, add the `"hooks"` block from `settings.example.json` into your existing config. The hooks section sits at the top level alongside your other settings.

### Customize your rules

Edit `~/.claude/hooks/critical-rules.md` with the rules YOU care about. These are the rules that get re-injected when Claude compacts your conversation. Things like:

- Which runtime to use (Bun? Node? Deno?)
- Proxy requirements
- File paths Claude keeps forgetting
- Project-specific gotchas

---

## The hooks, explained

### Nuke Guard

**File:** `nuke-guard.sh`
**Event:** `PreToolUse` on `Bash`

This is the big one. It catches commands that would cause irreversible damage to your system.

**What it blocks:**

| Command | Why |
|---------|-----|
| `rm -rf /` | Deletes your entire filesystem. Everything. Gone. |
| `rm -rf ~` or `rm -rf $HOME` | Deletes your entire home directory — documents, configs, SSH keys, projects, all of it. |
| `rm -rf /mnt/e` (WSL) or `/Volumes/X` (macOS) | Wipes an entire mounted drive. On WSL, that's your Windows drives. On macOS, that's external volumes. |
| `dd if=/dev/zero of=/dev/sda` | Overwrites a disk with zeros. Data recovery territory. |
| `mkfs.ext4 /dev/sda1` | Formats a partition. Same deal. |
| `fdisk`, `parted`, `gdisk`, `diskutil` | Modifies partition tables. `diskutil` is the macOS equivalent. |
| `--no-preserve-root` | A flag that exists specifically to let `rm` delete `/`. Nobody uses it by accident. |
| `shutdown`, `reboot`, `halt` | Shuts down or restarts your machine. |
| Fork bombs | Infinite process spawning. Freezes your system. |
| `chmod -R` / `chown -R` on `/`, `/etc`, `/usr`, `/System`, `/Library` | Recursive permission changes on system directories. Breaks everything. Includes macOS system paths. |

**What it does NOT block:**

- `rm -rf node_modules` — totally fine, that's normal dev work
- `rm -rf ./dist` — relative paths inside your project are fine
- `rm -rf /home/reaver47/project/build` — specific subdirectories are fine

The guard only triggers on commands that would nuke entire top-level directories or system resources.

---

### Protected Files

**File:** `protect-files.sh`
**Event:** `PreToolUse` on `Edit|Write`

Some files should almost never be edited by an AI agent. This hook blocks Claude from writing to:

| Pattern | Why |
|---------|-----|
| `.env`, `.env.local`, `.env.*` | Contains secrets — API keys, database passwords, tokens |
| `package-lock.json`, `bun.lockb`, `yarn.lock`, etc. | Auto-generated by package managers. Editing them manually breaks things. |
| `.github/workflows/*` | CI/CD pipelines. One bad edit and your deployments are broken. |
| `~/.ssh/*`, `~/.gnupg/*` | SSH keys and GPG keys. These are your identity. |
| `/etc/*`, `/boot/*`, `/Library/*`, `/System/*` | System configuration. Not Claude's business. Includes macOS system paths. |
| `*.keychain*` | macOS Keychain files. Your stored passwords. |
| `credentials.json`, `secrets.json`, `*_rsa*`, `id_ed25519` | Credential and key files. Obviously. |

When a file is blocked, Claude gets a clear message explaining why and telling it to ask you first. It's not a hard ban — it's a "check with the human" policy.

---

### Git Push Guard

**File:** `git-push-guard.sh`
**Event:** `PreToolUse` on `Bash`

Force-pushing to `main` rewrites shared history. If other people have pulled from that branch, their local copies are now broken. This hook prevents that.

**What it blocks:**
- `git push --force origin main` — force-push to main
- `git push -f origin master` — same thing, old naming
- `git push --force` (no branch specified) — could default to main, so blocked
- `git push --delete origin main` — deleting the main branch remotely

**What it allows:**
- `git push origin feature-branch` — normal push, no problem
- `git push -u origin my-branch` — setting upstream, fine
- `git push --force origin feature-branch` — force-pushing to your own feature branch is your call

---

### Desktop Notifications

**File:** `notify.sh`
**Event:** `Notification`

When Claude finishes a task and needs your input, or when it hits a permission prompt, this hook pops up a desktop notification so you don't have to keep staring at the terminal.

**How it works (auto-detects your platform):**
1. **macOS** — native `osascript` notification (no setup needed)
2. **WSL2** — Windows toast notification via `powershell.exe`
3. **Linux** — `notify-send` (requires a display server or WSLg)
4. **Fallback** — terminal bell (`\a`), works everywhere

No configuration needed — it picks the right method automatically.

---

### Compaction Reinject

**File:** `compact-reinject.sh`
**Event:** `SessionStart` with `compact` matcher

Here's the problem: Claude Code has a context window. When your conversation gets long, it "compacts" — summarizes older messages to free up space. During compaction, Claude can lose important rules and preferences you mentioned earlier.

This hook fixes that. Every time compaction happens, it reads your `critical-rules.md` file and re-injects those rules into Claude's context. Your rules survive compaction.

**Setup:** Edit `~/.claude/hooks/critical-rules.md` with your rules. Anything in that file gets re-injected.

---

## How to test

You can test any hook without risking anything by piping test JSON directly to the script:

```bash
# This should be BLOCKED
echo '{"tool_name":"Bash","tool_input":{"command":"rm -rf /"}}' | ~/.claude/hooks/nuke-guard.sh
echo $?  # Should output 2

# This should PASS
echo '{"tool_name":"Bash","tool_input":{"command":"ls -la"}}' | ~/.claude/hooks/nuke-guard.sh
echo $?  # Should output 0
```

Exit code `2` = blocked. Exit code `0` = allowed.

---

## Writing your own hooks

The pattern is simple:

```bash
#!/bin/bash
INPUT=$(cat)                                              # Read JSON from stdin
TOOL=$(echo "$INPUT" | jq -r '.tool_name // empty')       # Which tool is being used
CMD=$(echo "$INPUT" | jq -r '.tool_input.command // empty') # What command (for Bash)
FILE=$(echo "$INPUT" | jq -r '.tool_input.file_path // empty') # What file (for Edit/Write)

# Your logic here...

# exit 0  = allow the action
# exit 2  = block the action (stderr becomes the error message Claude sees)
```

Add your hook to `~/.claude/settings.json` under the appropriate event, and it's live immediately.

Some ideas:
- **Auto-run tests** after every file edit (`PostToolUse` on `Edit|Write`)
- **Block commands** that install global packages without asking (`PreToolUse` on `Bash`, match `npm install -g`)
- **Log every command** Claude runs for audit purposes (`PostToolUse` on `Bash`)
- **Enforce branch naming** conventions before pushing (`PreToolUse` on `Bash`, match `git push`)

---

## Requirements

- [Claude Code](https://claude.ai/code) (v1.0+)
- `jq` installed (`sudo apt install jq` / `brew install jq`)
- Bash 3.2+ (macOS ships 3.2, works fine)

---

## License

MIT — do whatever you want with it.

---

## Credits

Built by the team at **[Douro Digital](https://wearedouro.agency/)**.

We build AI agents, custom software, and the kind of tooling that makes your dev workflow feel like it's running on autopilot. If you're spending more time fighting your tools than building your product, that's the problem we solve.

We also do system audits — the kind where we actually find the revenue leaks, not just hand you a PDF full of buzzwords. Real findings, real fixes, real impact.

**[wearedouro.agency](https://wearedouro.agency/)**
