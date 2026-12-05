#!/usr/bin/env bash
# SubagentStop: send a subagent that must leave a handoff note back to write it, once.
set -u
HOOK_INPUT=$(cat)
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
load_config
init_session_dir
note=$(agent_note) || exit 0
[ -s "$note" ] && exit 0

# Ask only once, so a subagent that can't write the note still finishes.
[ "$(field .stop_hook_active)" = true ] && exit 0
echo "Before you finish, write your handoff note to $note, as described when you started." >&2
exit 2
