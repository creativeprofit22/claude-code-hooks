#!/bin/bash
# Post-Compaction Context Reinject — re-injects critical rules after context compaction
# SessionStart hook with matcher "compact"

cat ~/.claude/hooks/critical-rules.md 2>/dev/null || cat <<'EOF'
## Critical Rules (Re-injected after compaction)

- NEVER expose user's real IP. Always use proxy for web scraping, browser automation, auditing.
- Sneaky Snatcher auditor uses Bun, NOT Node. Repo: /mnt/e/Projects/sneaky-snatcher
- gsap-video-renderer uses Bun, NOT Node. Use aubio for audio, NOT librosa.
- Spa AI Platform: SMS/WhatsApp/Twilio are OUT OF SCOPE.
- Audit reports must be analyst-grade intelligence products, not scanner dumps.
- Reports go to: C:\Users\SPARTAN PC\Downloads\
- NEVER use EnterPlanMode.
- Subagent routing: Opus for judgment, Sonnet for gathering, Haiku for mechanical.
EOF

exit 0
