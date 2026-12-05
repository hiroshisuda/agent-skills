## Handoff notes

Context compaction drops detail. This session's handoff file is `{{handoff_file}}`, and a hook reads it back in after each compaction.

- For work that takes many steps or runs unattended, write the goal, the decisions made and why, the current state (branches, files, and commands that matter), and the next step in that file. Update it at each milestone and before anything long-running.
- Skip it for short tasks.
- The file is outside the working tree, and it's deleted after several days without changes. Don't put secrets in it.
