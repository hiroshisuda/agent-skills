#!/usr/bin/env bash
# Tests for scripts/subagent-start.sh.
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$here/lib.sh"
root="$(cd "$here/.." && pwd)"

output=$(echo '{"agent_id":"a1","agent_type":"implementer"}' | CLAUDE_PLUGIN_ROOT="$root" "$root/scripts/subagent-start.sh")
check "exits 0" 0 $?
check "names the SubagentStart event" SubagentStart "$(jq -r '.hookSpecificOutput.hookEventName' <<<"$output")"
check "passes CONVENTIONS.md unchanged" "$(cat "$root/CONVENTIONS.md")" "$(jq -r '.hookSpecificOutput.additionalContext' <<<"$output")"

finish
