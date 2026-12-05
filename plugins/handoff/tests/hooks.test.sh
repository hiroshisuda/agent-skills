#!/usr/bin/env bash
# Tests for the handoff plugin's hooks. Run all tests with plugins/handoff/tests/run.sh.
set -u
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib.sh
. "$here/lib.sh"
scripts="$here/../scripts"
export CLAUDE_PLUGIN_ROOT="$here/.."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export XDG_STATE_HOME="$tmp/state"
unset CLAUDE_HANDOFF_DIR
repo="$tmp/repo"
git init -q -b main "$repo"
git -C "$repo" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
root="$tmp/state/claude-handoff/$(printf '%s' "$repo" | tr -c 'A-Za-z0-9._\n-' -)"
dir="$root/s1"

input() { # session, cwd, extra JSON fields
  printf '{"session_id":"%s","cwd":"%s"%s}' "$1" "$2" "${3:-}"
}
run() { # script, JSON input; prints the exit code after the output
  local out code
  out=$("$scripts/$1" <<<"$2" 2>&1)
  code=$?
  printf '%s\n%s' "$out" "$code"
}
code() { tail -n 1 <<<"$1"; }
has() { [[ $2 == *"$1"* ]] && echo yes || echo no; }

# SessionStart on startup: the guide with this session's path, no restore.
out=$(run session-start.sh "$(input s1 "$repo" ',"source":"startup"')")
check "startup exits 0" 0 "$(code "$out")"
check "startup names the handoff file" yes "$(has "\`$dir/handoff.md\`" "$out")"
check "startup doesn't restore" no "$(has "Context was just compacted" "$out")"

# Worktrees share the main repository's handoff directory.
git -C "$repo" worktree add -q "$tmp/wt" -b wt
out=$(run session-start.sh "$(input s1 "$tmp/wt" ',"source":"startup"')")
check "worktree shares the main checkout's directory" yes "$(has "$dir/handoff.md" "$out")"

# Outside a repository, the directory is named after the working directory.
mkdir "$tmp/plain"
out=$(run session-start.sh "$(input s1 "$tmp/plain" ',"source":"startup"')")
check "non-repo is named after its directory" yes "$(has "$(printf '%s' "$tmp/plain" | tr -c 'A-Za-z0-9._\n-' -)/s1/handoff.md" "$out")"
out=$(CLAUDE_HANDOFF_DIR="$tmp/custom" run session-start.sh "$(input s1 "$tmp/plain" ',"source":"startup"')")
check "base directory is configurable" yes "$(has "\`$tmp/custom/" "$out")"

# Unsafe or missing session IDs produce nothing.
check "unsafe session id is ignored" "
0" "$(run session-start.sh "$(input ../x "$repo" ',"source":"startup"')")"

# SessionStart after compaction without a handoff file.
out=$(run session-start.sh "$(input s1 "$repo" ',"source":"compact"')")
check "compact without file says so" yes "$(has "No handoff file was written" "$out")"

# SessionStart after compaction with a handoff file and subagent notes.
mkdir -p "$dir/agents"
printf 'Goal: ship csv export\nNext: review layer 2\n' >"$dir/handoff.md"
printf 'Work branch: csv-export-work\nStatus: done\nline 3\nline 4\n' >"$dir/agents/a1.md"
out=$(run session-start.sh "$(input s1 "$repo" ',"source":"compact"')")
check "compact restores the file" yes "$(has "Next: review layer 2" "$out")"
check "compact lists subagent notes" yes "$(has "- $dir/agents/a1.md" "$out")"
check "compact shows a note's first lines" yes "$(has "    Status: done" "$out")"
check "compact leaves out the rest of a note" no "$(has "line 4" "$out")"
check "compact still prints the guide" yes "$(has "## Handoff notes" "$out")"

out=$(CLAUDE_HANDOFF_MAX_BYTES=10 run session-start.sh "$(input s1 "$repo" ',"source":"compact"')")
check "long file is cut" yes "$(has "[Cut at 10 of" "$out")"
check "cut drops the tail" no "$(has "Next: review" "$out")"

# Pruning removes other sessions' stale directories only.
mkdir -p "$root/old" "$root/fresh"
touch "$root/fresh/handoff.md"
touch -d '10 days ago' "$root/old/handoff.md" "$root/old"
touch -d '10 days ago' "$dir/handoff.md"
run session-start.sh "$(input s1 "$repo" ',"source":"startup"')" >/dev/null
check "prunes a stale directory" no "$([ -d "$root/old" ] && echo yes || echo no)"
check "keeps a fresh directory" yes "$([ -d "$root/fresh" ] && echo yes || echo no)"
check "keeps the current session" yes "$([ -d "$dir" ] && echo yes || echo no)"
mkdir -p "$root/old"
touch -d '10 days ago' "$root/old"
CLAUDE_HANDOFF_RETENTION_DAYS=30 run session-start.sh "$(input s1 "$repo" ',"source":"startup"')" >/dev/null
check "retention is configurable" yes "$([ -d "$root/old" ] && echo yes || echo no)"

out=$(CLAUDE_HANDOFF_RETENTION_DAYS=soon run session-start.sh "$(input s1 "$repo" ',"source":"startup"')")
check "invalid config fails" 1 "$(code "$out")"
check "invalid config is explained" yes "$(has "CLAUDE_HANDOFF_RETENTION_DAYS must be a positive integer" "$out")"

# PreCompact keeps the paths in the summary.
out=$(run pre-compact.sh "$(input s1 "$repo")")
check "pre-compact names the handoff file" yes "$(has "$dir/handoff.md" "$out")"

# SubagentStart: only matching agent types get a note path.
implementer=',"agent_id":"a2","agent_type":"orchestration:implementer"'
out=$(run subagent-start.sh "$(input s1 "$repo" "$implementer")")
check "implementer gets its note path" "$dir/agents/a2.md" \
  "$(head -n 1 <<<"$out" | jq -r '.hookSpecificOutput.additionalContext' | grep -o "$dir/agents/a2.md" | head -n 1)"
check "other agents get nothing" "
0" "$(run subagent-start.sh "$(input s1 "$repo" ',"agent_id":"a3","agent_type":"Explore"')")"
out=$(CLAUDE_HANDOFF_AGENTS='Explore' run subagent-start.sh "$(input s1 "$repo" ',"agent_id":"a3","agent_type":"Explore"')")
check "agent types are configurable" yes "$(has "$dir/agents/a3.md" "$out")"
check "unsafe agent id is ignored" "
0" "$(run subagent-start.sh "$(input s1 "$repo" ',"agent_id":"../x","agent_type":"implementer"')")"

# SubagentStop: send a matching agent back once if its note is missing.
out=$(run subagent-stop.sh "$(input s1 "$repo" "$implementer")")
check "missing note blocks" 2 "$(code "$out")"
check "block names the note" yes "$(has "$dir/agents/a2.md" "$out")"
check "stop after being sent back is allowed" 0 \
  "$(code "$(run subagent-stop.sh "$(input s1 "$repo" "$implementer,\"stop_hook_active\":true")")")"
echo 'Work branch: x' >"$dir/agents/a4.md"
check "written note is allowed" 0 \
  "$(code "$(run subagent-stop.sh "$(input s1 "$repo" ',"agent_id":"a4","agent_type":"implementer"')")")"
check "other agents are allowed" 0 \
  "$(code "$(run subagent-stop.sh "$(input s1 "$repo" ',"agent_id":"a5","agent_type":"Explore"')")")"

finish
