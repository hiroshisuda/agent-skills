#!/usr/bin/env bash
# SubagentStart: give each subagent the preferences that apply to it, since SessionStart context reaches only the main session.
root="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
context=$(awk 'BEGIN { ORS = "" }
  { gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); gsub(/\t/, "\\t"); gsub(/\r/, "\\r")
    if (NR > 1) print "\\n"; print }' "$root/SUBAGENT.md")
printf '{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"%s"}}\n' "$context"
