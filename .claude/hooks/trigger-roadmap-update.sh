#!/usr/bin/env bash
# Stop hook: only blocks the stop (asking Claude to run roadmap-updater)
# when application code has actually changed since the last check. This is
# content-driven rather than once-per-turn: docs/chat-only turns, agent/hook
# tooling changes, or a second stop within the same task all no-op silently,
# since nothing under lib/, test/, android/, ios/, or pubspec.yaml changed.
#
# .claude/ (this tooling) and README.md (the agent's own output) are
# excluded from the signature on purpose: neither should count as "new work
# to check", and excluding README.md specifically is what stops the
# roadmap-updater's own edit from re-triggering itself on the next stop.
set -euo pipefail
input="$(cat)"
sid="$(printf '%s' "$input" | jq -r '.session_id // "unknown"')"
sigfile="/tmp/claude-roadmap-updater-${sid}.sig"

repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$repo_root"

sig="$(
  {
    git diff HEAD -- . ':!.claude' ':!README.md' 2>/dev/null
    git status --porcelain --untracked-files=all -- . ':!.claude' ':!README.md' 2>/dev/null \
      | awk '/^\?\?/ {print $2}' \
      | while IFS= read -r f; do [ -f "$f" ] && cat "$f"; done
  } | git hash-object --stdin 2>/dev/null
)"
sig="${sig:-no-git}"

if [ -f "$sigfile" ] && [ "$(cat "$sigfile")" = "$sig" ]; then
  echo '{"continue": true}'
  exit 0
fi

echo "$sig" > "$sigfile"
cat <<'EOF'
{"decision": "block", "reason": "Application code changed since the last roadmap check. Before ending this turn: invoke the roadmap-updater subagent (Agent tool, subagent_type \"roadmap-updater\") so it can check whether the work just done completes any item in README.md's Roadmap checklist, and update it if so. Once it reports back, stop normally."}
EOF
