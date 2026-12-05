#!/usr/bin/env bash
# SubagentStart: give each subagent the coding conventions, since SessionStart context reaches only the main session.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

printf '{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"%s"}}\n' \
  "$(json_escape <"$PLUGIN_ROOT/CONVENTIONS.md")"
