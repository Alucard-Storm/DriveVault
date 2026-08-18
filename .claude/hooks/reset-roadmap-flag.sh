#!/usr/bin/env bash
# UserPromptSubmit hook: clears this session's "roadmap-updater already ran"
# marker so the Stop hook (trigger-roadmap-update.sh) fires again for the new task.
set -euo pipefail
input="$(cat)"
sid="$(printf '%s' "$input" | jq -r '.session_id // "unknown"')"
rm -f "/tmp/claude-roadmap-updater-${sid}.flag"
