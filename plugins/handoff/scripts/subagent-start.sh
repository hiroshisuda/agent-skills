#!/usr/bin/env bash
# SubagentStart: tell a subagent that must leave a handoff note where to write it.
set -u
HOOK_INPUT=$(cat)
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
load_config
init_session_dir
note=$(agent_note) || exit 0
mkdir -p "$(dirname "$note")"

context="Write your handoff note to $note before you finish, and update it as you go. The agent that dispatched you reads it after its context is compacted, so it must stand on its own. Start with your work branch and the subtask's goal on the first line, then give your status, what changed, the tests you ran, your assumptions and decisions, and any open questions. If you're sent more work, update the note before you finish again."
printf '{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"%s"}}\n' \
  "$(printf '%s' "$context" | json_escape)"
