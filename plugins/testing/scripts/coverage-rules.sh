#!/usr/bin/env bash
# Coverage rules shared by the testing plugin's hook and its tests. Source this file; don't run it.

# Code files whose coverage pragmas are checked.
is_code_file() { # path
  case "$1" in
    *.py | *.pyi | *.ts | *.tsx | *.mts | *.cts | *.js | *.jsx | *.mjs | *.cjs) return 0 ;;
  esac
  return 1
}

# Files that may hold coverage thresholds or exclusions.
is_coverage_config() { # path
  case "$(basename "$1")" in
    package.json | pyproject.toml | setup.cfg | tox.ini | .coveragerc | .nycrc | .nycrc.* | .c8rc | .c8rc.* | \
      jest.config.* | vitest.config.* | vite.config.* | vitest.workspace.*) return 0 ;;
  esac
  return 1
}

# Print "line: text" for each coverage pragma in file $1 with no reason after it.
unreasoned_pragmas() { # file
  grep -nE \
    -e '(istanbul|c8|v8)[[:space:]]+ignore[[:space:]]+(next|if|else|file|start)([[:space:]]+[0-9]+)?([[:space:]]+@preserve)?[[:space:]]*(\*/|$)' \
    -e '#[[:space:]]*(pragma|PRAGMA):?[[:space:]]*(no|NO)[[:space:]]*(cover|COVER|branch|BRANCH)[[:space:]]*:?[[:space:]]*$' \
    "$1"
}

# Print "key value" for each coverage threshold in the text on stdin.
thresholds() {
  grep -oE '"?(fail_under|fail-under|lines|branches|functions|statements)"?[[:space:]]*[:=][[:space:]]*[0-9]+(\.[0-9]+)?' |
    sed -E 's/^"?([a-z_-]+)"?[[:space:]]*[:=][[:space:]]*/\1 /'
}

# Print a line for each threshold that is lower, or gone, in text $2 than in text $1.
# Keys that repeat (global and per-file thresholds) compare by their lowest value.
lowered_thresholds() { # old text, new text
  awk '
    FNR == 1 { side++ }
    NF != 2 { next }
    side == 1 && (!($1 in old) || $2 < old[$1]) { old[$1] = $2 }
    side == 2 && (!($1 in new) || $2 < new[$1]) { new[$1] = $2 }
    END {
      for (key in old) {
        if (!(key in new)) print key " was " old[key] ", now removed"
        else if (new[key] + 0 < old[key] + 0) print key " was " old[key] ", now " new[key]
      }
    }' <(printf '%s\n' "$1" | thresholds; echo) <(printf '%s\n' "$2" | thresholds; echo) | sort
}

# Print lines added in text $2 that look like coverage exclusions.
added_exclusions() { # old text, new text
  diff <(printf '%s\n' "$1") <(printf '%s\n' "$2") |
    sed -n 's/^> //p' |
    grep -E '"!|'"'"'!|omit|exclude|[Ii]gnore[A-Za-z]*Patterns|no cover|istanbul ignore|[cv]8 ignore'
}
