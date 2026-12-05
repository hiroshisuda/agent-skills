#!/usr/bin/env bash
# Shared helpers for the handoff plugin's hooks. Source this file after setting HOOK_INPUT; don't run it.

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

# Print a field of the hook's JSON input. $1 is a jq path such as .session_id.
field() { printf '%s' "$HOOK_INPUT" | jq -r "$1 // empty"; }

# Load and validate configuration from the environment, once per hook run.
# CLAUDE_HANDOFF_RETENTION_DAYS: delete handoff directories untouched for this many days (default 7).
# CLAUDE_HANDOFF_AGENTS: space-separated glob patterns of subagent types that must write a note.
# CLAUDE_HANDOFF_DIR: where handoff directories live (read by handoff_root).
# CLAUDE_HANDOFF_MAX_BYTES: most bytes of handoff.md read back in after compaction (default 20000).
load_config() {
  RETENTION_DAYS="${CLAUDE_HANDOFF_RETENTION_DAYS:-7}"
  AGENT_PATTERNS="${CLAUDE_HANDOFF_AGENTS:-*implementer}"
  MAX_BYTES="${CLAUDE_HANDOFF_MAX_BYTES:-20000}"
  local name value
  for name in RETENTION_DAYS MAX_BYTES; do
    value="${!name}"
    if ! [[ $value =~ ^[1-9][0-9]*$ ]]; then
      echo "handoff plugin: CLAUDE_HANDOFF_$name must be a positive integer, not '$value'." >&2
      exit 1
    fi
  done
}

# Succeed if $1 is safe to use as a single path component.
safe_id() { [[ $1 =~ ^[A-Za-z0-9_-]+$ ]]; }

# Directory holding every session's handoff directory for the project at $1, under
# CLAUDE_HANDOFF_DIR (default: $XDG_STATE_HOME/claude-handoff). Claude Code won't write inside .git
# or ~/.claude, so it lives here. Inside a git repository the project is named after its common .git
# dir, so all worktrees share one directory.
handoff_root() { # cwd
  local base="${CLAUDE_HANDOFF_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/claude-handoff}" project
  if project=$(git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null); then
    project=${project%/.git}
  else
    project=$(cd "$1" 2>/dev/null && pwd -P) || project=$1
  fi
  printf '%s/%s' "$base" "${project//[^A-Za-z0-9._-]/-}"
}

# Set SESSION_DIR from the hook input, or exit quietly when it can't be worked out.
init_session_dir() {
  command -v jq >/dev/null 2>&1 || exit 0
  local session cwd
  session=$(field .session_id)
  cwd=$(field .cwd)
  safe_id "$session" || exit 0
  SESSION_DIR="$(handoff_root "${cwd:-$PWD}")/$session"
}

# Succeed if subagent type $1 matches one of AGENT_PATTERNS.
needs_note() { # agent_type
  local pattern
  local -a patterns
  read -ra patterns <<<"$AGENT_PATTERNS"
  for pattern in "${patterns[@]}"; do
    # shellcheck disable=SC2053 # the pattern is a glob on purpose
    [[ $1 == $pattern ]] && return 0
  done
  return 1
}

# Path of the handoff note for the subagent in the hook input. Fails if it needs none.
agent_note() {
  local agent_id agent_type
  agent_id=$(field .agent_id)
  agent_type=$(field .agent_type)
  safe_id "$agent_id" && needs_note "$agent_type" || return 1
  printf '%s/agents/%s.md' "$SESSION_DIR" "$agent_id"
}

json_escape() {
  awk 'BEGIN { ORS = "" }
    { gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); gsub(/\t/, "\\t"); gsub(/\r/, "\\r")
      if (NR > 1) print "\\n"; print }'
}
