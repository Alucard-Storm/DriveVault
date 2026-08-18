#!/usr/bin/env bash
# Stop hook: the first time Claude tries to finish a task, block the stop and
# tell it to run the roadmap-updater subagent. The marker file (cleared by
# reset-roadmap-flag.sh on the next user prompt) makes this fire once per
# task instead of looping forever, since the roadmap-updater's own turn also
# triggers a Stop event.
set -euo pipefail
input="$(cat)"
sid="$(printf '%s' "$input" | jq -r '.session_id // "unknown"')"
flag="/tmp/claude-roadmap-updater-${sid}.flag"

if [ -f "$flag" ]; then
  echo '{"continue": true}'
else
  touch "$flag"
  cat <<'EOF'
{"decision": "block", "reason": "Before ending this turn: invoke the roadmap-updater subagent (Agent tool, subagent_type \"roadmap-updater\") so it can check whether the work just done completes any item in README.md's Roadmap checklist, and update it if so. Once it reports back, stop normally."}
EOF
fi
