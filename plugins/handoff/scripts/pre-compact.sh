#!/usr/bin/env bash
# PreCompact: ask the summary to keep the paths of the handoff files, which a hook reads back in.
set -u
HOOK_INPUT=$(cat)
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
init_session_dir

echo "Keep these paths in the summary, verbatim: the session handoff file $SESSION_DIR/handoff.md, and each subagent handoff note under $SESSION_DIR/agents/ along with the subtask it belongs to."
exit 0
