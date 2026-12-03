#!/usr/bin/env bash
# Coverage rules shared by the testing plugin's hook and its tests. Source this file; don't run it.
# To support another stack, add its file names below and its syntax to the patterns, then add tests.

# Code files whose inline coverage exclusions are checked.
is_code_file() { # path
  case "$1" in
    *.py | *.pyi | *.ts | *.tsx | *.mts | *.cts | *.js | *.jsx | *.mjs | *.cjs | \
      *.go | *.rs | *.cs | *.rb | *.java | *.kt | *.kts) return 0 ;;
  esac
  return 1
}

# Files that may hold coverage thresholds or exclusions: coverage tool configs, and CI files
# that pass thresholds as flags.
is_coverage_config() { # path
  case "$(basename "$1")" in
    pyproject.toml | setup.cfg | tox.ini | .coveragerc | \
      package.json | .nycrc | .nycrc.* | .c8rc | .c8rc.* | jest.config.* | vitest.config.* | vite.config.* | vitest.workspace.* | \
      .testcoverage.yml | .testcoverage.yaml | \
      build.gradle | build.gradle.kts | pom.xml | \
      *.csproj | Directory.Build.props | *.runsettings | \
      .simplecov | codecov.yml | .codecov.yml | \
      .gitlab-ci.yml | Makefile | justfile | Justfile) return 0 ;;
  esac
  case "$1" in
    */.github/workflows/*.yml | */.github/workflows/*.yaml) return 0 ;;
  esac
  return 1
}

# Print "line: text" for each inline coverage exclusion in file $1 with no reason after it.
unreasoned_pragmas() { # file
  grep -nE \
    -e '(istanbul|c8|v8)[[:space:]]+ignore[[:space:]]+(next|if|else|file|start)([[:space:]]+[0-9]+)?([[:space:]]+(--[[:space:]]*)?@preserve)?[[:space:]]*(\*/|$)' \
    -e '#[[:space:]]*(pragma|PRAGMA):?[[:space:]]*(no|NO)[[:space:]]*(cover|COVER|branch|BRANCH)[[:space:]]*:?[[:space:]]*$' \
    -e '//[[:space:]]*coverage-ignore[[:space:]]*$' \
    -e 'coverage\(off\)\)?\][[:space:]]*$' \
    -e '\[ExcludeFromCodeCoverage(Attribute)?(\([[:space:]]*\))?\]' \
    "$1"
}

# Print "key value" for each coverage threshold in the text on stdin, with the key in lowercase.
# Covers assignments (`fail_under = 100`, `"lines": 100`), flags (`--fail-under-lines 100`),
# calls (`minBound(100)`), and XML elements (`<Threshold>100</Threshold>`).
thresholds() {
  local keys='cov-fail-under|fail-under-lines|fail-under-regions|fail-under-functions|fail_under|fail-under'
  keys="$keys|minimum_coverage|minimum|minbound|threshold|statements|functions|branches|branch|lines|line"
  keys="$keys|total|package|file"
  grep -oiE "(^|[^a-z0-9_])($keys)['\"]?[[:space:]]*[:=(>]?[[:space:]]*['\"]?[[:space:]]*[0-9]+(\.[0-9]+)?" |
    sed -E "s/^[^a-zA-Z]*//; s/['\"]?[[:space:]]*[:=(>]?[[:space:]]*['\"]?[[:space:]]*([0-9.]+)$/ \1/" |
    awk '{ print tolower($1), $2 }'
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
    grep -iE '"!|'"'"'!|omit|exclud|ignore|add_filter|nocov|no cover|coverage\(off\)'
}
