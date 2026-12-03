#!/usr/bin/env bash
# SessionStart: delete stale handoff directories, then tell Claude where its handoff file is.
# After compaction, read the handoff file back in and list the subagents' notes.
set -u
HOOK_INPUT=$(cat)
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

if ! command -v jq >/dev/null 2>&1; then
  echo "Note from the handoff plugin: jq is not installed, so handoff notes aren't set up or restored after compaction. Tell the user once, early on, to install it (https://jqlang.org/download)."
  exit 0
fi
load_config
init_session_dir

# Delete other sessions' directories with nothing changed in RETENTION_DAYS days.
prune() {
  local root dir
  root=$(dirname "$SESSION_DIR")
  [ -d "$root" ] || return 0
  for dir in "$root"/*/; do
    dir=${dir%/}
    [ -d "$dir" ] && [ "$dir" != "$SESSION_DIR" ] || continue
    [ -z "$(find "$dir" -mtime "-$RETENTION_DAYS" -print -quit)" ] && rm -rf -- "$dir"
  done
}

# Print the first lines of each subagent note.
list_agent_notes() {
  local note
  for note in "$SESSION_DIR"/agents/*.md; do
    [ -f "$note" ] || continue
    printf -- '- %s\n' "$note"
    head -n 3 "$note" | sed 's/^/    /'
  done
}

restore() {
  local file="$SESSION_DIR/handoff.md" size notes
  echo "Context was just compacted. Below are the handoff notes written before compaction. Where they're more specific than the summary, trust them, and continue from their next step."
  echo
  if [ -f "$file" ]; then
    size=$(wc -c <"$file")
    echo "## $file"
    echo
    head -c "$MAX_BYTES" "$file"
    [ "$size" -gt "$MAX_BYTES" ] && printf '\n\n[Cut at %s of %s bytes. Read the file for the rest.]\n' "$MAX_BYTES" "$size"
    echo
  else
    echo "No handoff file was written before compaction. From now on, keep $file up to date, as described below."
    echo
  fi
  notes=$(list_agent_notes)
  if [ -n "$notes" ]; then
    echo "## Subagent handoff notes"
    echo
    echo "Read a note in full when you need it, such as when reviewing or integrating that subagent's work."
    echo
    printf '%s\n' "$notes"
    echo
  fi
}

prune
[ "$(field .source)" = compact ] && restore
guide=$(cat "$PLUGIN_ROOT/HANDOFF.md")
printf '%s\n' "${guide//"{{handoff_file}}"/$SESSION_DIR/handoff.md}"
exit 0
