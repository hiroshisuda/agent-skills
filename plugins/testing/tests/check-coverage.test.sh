#!/usr/bin/env bash
# Tests for the coverage check. Run all tests with plugins/testing/tests/run.sh.
set -u
here=$(cd "$(dirname "$0")" && pwd)
scripts="$here/../scripts"
# shellcheck source=lib.sh
. "$here/lib.sh"
# shellcheck source=../scripts/coverage-rules.sh
. "$scripts/coverage-rules.sh"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Pragmas
pragma_flagged() { # description, line, expected (1 flagged, empty not)
  printf '%s\n' "$2" >"$work/code"
  check "$1" "$3" "$([ -n "$(unreasoned_pragmas "$work/code")" ] && echo 1)"
}
pragma_flagged "bare istanbul" '/* istanbul ignore next */' 1
pragma_flagged "istanbul with count only" '/* istanbul ignore next 2 */' 1
pragma_flagged "istanbul @preserve only" '/* istanbul ignore if @preserve */' 1
pragma_flagged "c8 start line comment" '// c8 ignore start' 1
pragma_flagged "bare python pragma" 'main()  # pragma: no cover' 1
pragma_flagged "python no branch" 'if x:  # pragma: no branch' 1
pragma_flagged "istanbul with reason" '/* istanbul ignore next -- provider wiring only */' ""
pragma_flagged "c8 stop needs no reason" '/* c8 ignore stop */' ""
pragma_flagged "python with reason" 'main()  # pragma: no cover - entry point' ""
pragma_flagged "plain code" 'const ignore = next;' ""

# Thresholds
jest_old='"coverageThreshold": { "global": { "lines": 100, "branches": 100 } }'
check "same thresholds pass" "" "$(lowered_thresholds "$jest_old" "$jest_old")"
check "raised threshold passes" "" "$(lowered_thresholds '"lines": 90' '"lines": 100')"
check "lowered jest threshold" "branches was 100, now 95" \
  "$(lowered_thresholds "$jest_old" '"coverageThreshold": { "global": { "lines": 100, "branches": 95 } }')"
check "removed jest threshold" "branches was 100, now removed" \
  "$(lowered_thresholds "$jest_old" '"coverageThreshold": { "global": { "lines": 100 } }')"
check "lowered fail_under" "fail_under was 100, now 90" "$(lowered_thresholds 'fail_under = 100' 'fail_under = 90')"
check "lowered vitest decimal" "lines was 100, now 99.5" "$(lowered_thresholds 'lines: 100,' 'lines: 99.5,')"
check "new threshold passes" "" "$(lowered_thresholds '' 'fail_under = 100')"
check "lower per-file threshold counts" "lines was 100, now 80" \
  "$(lowered_thresholds '"lines": 100' $'"lines": 100\n"./src/a.ts": { "lines": 80 }')"

# Exclusions
check "new jest negation noted" '    "!src/app/**",' \
  "$(added_exclusions $'"collectCoverageFrom": [\n    "src/**/*.ts",' $'"collectCoverageFrom": [\n    "src/**/*.ts",\n    "!src/app/**",')"
check "new omit noted" 'omit = ["src/main.py"]' "$(added_exclusions '' 'omit = ["src/main.py"]')"
check "unrelated change not noted" "" "$(added_exclusions '"name": "a"' '"name": "b"')"

# The hook end to end
run_hook() { # json → "exit:<code>"
  printf '%s' "$1" | "$scripts/check-coverage.sh" >"$work/out" 2>"$work/err"
  echo "exit:$?"
}
printf 'run()  # pragma: no cover\n' >"$work/main.py"
check "hook blocks a bare pragma" "exit:2" "$(run_hook "{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$work/main.py\"}}")"
check "hook names the line" 1 "$(grep -q '1:run()' "$work/err" && echo 1)"
printf 'run()  # pragma: no cover - entry point\n' >"$work/main.py"
check "hook passes a reasoned pragma" "exit:0" "$(run_hook "{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$work/main.py\"}}")"

printf '[tool.coverage.report]\nfail_under = 90\n' >"$work/pyproject.toml"
edit="{\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$work/pyproject.toml\",\"old_string\":\"fail_under = 100\",\"new_string\":\"fail_under = 90\"}}"
check "hook blocks a lowered threshold" "exit:2" "$(run_hook "$edit")"
check "hook reports the threshold" 1 "$(grep -q 'fail_under was 100, now 90' "$work/err" && echo 1)"

git -C "$work" init -q && git -C "$work" add pyproject.toml &&
  git -C "$work" -c user.name=t -c user.email=t@example.test commit -qm init
printf '[tool.coverage.report]\nfail_under = 80\n' >"$work/pyproject.toml"
check "hook compares a write with HEAD" "exit:2" \
  "$(run_hook "{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$work/pyproject.toml\"}}")"

printf '[tool.coverage.run]\nomit = ["src/main.py"]\n[tool.coverage.report]\nfail_under = 90\n' >"$work/pyproject.toml"
check "hook notes an exclusion without blocking" "exit:0" \
  "$(run_hook "{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$work/pyproject.toml\"}}")"
check "note is hook context" 'omit = ["src/main.py"]' \
  "$(jq -r .hookSpecificOutput.additionalContext "$work/out" | tail -n 1)"

printf 'x\n' >"$work/README.md"
check "hook ignores other files" "exit:0" "$(run_hook "{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$work/README.md\"}}")"

finish
