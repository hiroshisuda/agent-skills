#!/usr/bin/env bash
# Tests for scripts/vale-check.sh. Run all tests with plugins/docs/tests/run.sh.
set -u
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib.sh
. "$here/lib.sh"
export CLAUDE_PLUGIN_ROOT="$here/.."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
text='Moreover, it is crucial to delve into this.'
mkdir -p "$tmp/claude-handoff/project/s1"
printf '%s\n' "$text" >"$tmp/claude-handoff/project/s1/handoff.md"
printf '%s\n' "$text" >"$tmp/doc.md"

run() { echo "{\"tool_input\":{\"file_path\":\"$1\"}}" | "$here/../scripts/vale-check.sh" >/dev/null 2>&1; echo $?; }

check "skips handoff notes" 0 "$(run "$tmp/claude-handoff/project/s1/handoff.md")"
if command -v vale >/dev/null 2>&1; then
  check "still lints other docs" 2 "$(run "$tmp/doc.md")"
else
  echo "vale-check.test.sh: vale isn't installed, so the lint check is skipped"
fi

finish
