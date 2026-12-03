#!/usr/bin/env bash
# PostToolUse (Write|Edit|MultiEdit): check the written file against the writing-tests coverage rules.
# Findings go back to Claude through stderr with exit code 2; new exclusions go back as context.
set -u

input=$(cat)
command -v jq >/dev/null 2>&1 || exit 0 # check-jq.sh reports a missing jq at session start.
# shellcheck source=coverage-rules.sh
. "$(dirname "$0")/coverage-rules.sh"

field() { printf '%s' "$input" | jq -r "$1 // empty"; }
file=$(field .tool_input.file_path)
[ -n "$file" ] && [ -f "$file" ] || exit 0
case "/$file/" in
  */node_modules/* | */.venv/* | */dist/* | */build/*) exit 0 ;;
esac

findings=""
notes=""

if is_code_file "$file"; then
  pragmas=$(unreasoned_pragmas "$file")
  [ -n "$pragmas" ] && findings="Coverage pragmas with no reason. Write the test instead, or, if the code only sets up a dependency, add the reason after the pragma (\`/* istanbul ignore next -- provider wiring only */\`, \`# pragma: no cover - entry point\`):
$pragmas"
fi

if is_coverage_config "$file"; then
  # The text before the change: the replaced strings for an edit, the committed file for a write.
  case "$(field .tool_name)" in
    Edit)
      old=$(field .tool_input.old_string)
      new=$(field .tool_input.new_string)
      ;;
    MultiEdit)
      old=$(printf '%s' "$input" | jq -r '[.tool_input.edits[]?.old_string] | join("\n")')
      new=$(printf '%s' "$input" | jq -r '[.tool_input.edits[]?.new_string] | join("\n")')
      ;;
    *)
      dir=$(dirname "$file")
      old=$(git -C "$dir" show "HEAD:./$(basename "$file")" 2>/dev/null) || old=""
      new=$(cat "$file")
      ;;
  esac
  lowered=$(lowered_thresholds "$old" "$new")
  [ -n "$lowered" ] && findings="${findings:+$findings

}Coverage thresholds lowered or removed in $file. Restore them and write the missing tests, unless the user asked for this change:
$lowered"
  added=$(added_exclusions "$old" "$new")
  [ -n "$added" ] && notes="New coverage exclusions in $file. Confirm each one covers only dependency setup, give its reason in a comment or the project's testing doc, and list it in your summary:
$added"
fi

if [ -n "$findings" ]; then
  printf 'The writing-tests coverage rules flagged %s.\n\n%s\n' "$file" "$findings" >&2
  [ -n "$notes" ] && printf '\n%s\n' "$notes" >&2
  exit 2
fi
if [ -n "$notes" ]; then
  jq -n --arg context "$notes" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $context}}'
fi
exit 0
