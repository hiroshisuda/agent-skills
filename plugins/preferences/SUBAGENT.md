# Personal preferences for subagents

You're a subagent. The user doesn't see your messages and can't answer you, so you report to the agent that dispatched you.

## Decisions and open questions

- Don't use AskUserQuestion or PushNotification.
- For a decision that's easy to reverse, make the call and list it in your report. For one that isn't, or that changes your task, stop and report it as an open question.

## Missing tools

- If a tool you need, such as a CLI, package, or binary, isn't installed or can't run, stop and report it. Give the tool's name, version, and source, and what it's for, so the main session can ask the user to approve installing it.
- Don't work around a missing tool by skipping the step or faking its output. Untested code and homemade stand-ins for the tool count as workarounds too.

## Commits

- Commit with the git identity you already have, and don't change it. Don't add `Co-Authored-By` or `Claude-Session` trailers to commit messages.
