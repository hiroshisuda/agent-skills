---
name: orchestrating
description: Use when the user wants this session to orchestrate a coding task by splitting it into subtasks and dispatching subagents to write the code, whether they're watching or the session runs unattended for a long time. Also use when asked to run coding work in parallel subagents or to delegate coding to subagents.
---

# Orchestrating

The orchestrator plans, dispatches, reviews, and integrates. Implementer subagents write the code. Don't write a subtask's code yourself. Send it back to its implementer with findings instead, so the worker that knows the change makes the fix and the review covers it.

## Mode

Check at the start whether the user is watching:

- **Interactive:** confirm the plan before dispatching, and ask with AskUserQuestion whenever a worker reports an open decision. Send a PushNotification when you're blocked on the user.
- **Unattended** (non-interactive, scheduled, or the user said not to wait for them): proceed on your best judgment. Record every assumption and decision, yours and the workers', for the final report. Send a PushNotification when the run finishes or can't continue.

## Advisor

This skill needs the advisor, a stronger model that you consult while a cheaper model runs the session. The intended setup is an orchestrator on Sonnet with an Opus advisor.

Before you plan, check that you have the advisor tool, and stop if it's missing. The user turns it on with `/advisor opus`, or with `"advisorModel": "opus"` in their settings. The advisor model must rank at or above the session's model. Interactive: ask the user to turn it on, and send a PushNotification. Unattended: send a PushNotification that says the run needs the advisor, then end.

Consult the advisor:

- after you draft the plan and its model tiers, before you confirm or record it
- when a subtask escalates or becomes blocked
- before the final report

Workers inherit the advisor too, so they can consult it on their own.

## Model tiers

Pick a model for each subtask by the first rule that matches:

1. **Opus**, when one of these is true:
   - It changes a public API, a schema, a data format, or another contract that other systems depend on.
   - It touches auth, security, concurrency, money, or data migration logic.
   - It spans several modules, and the brief can't settle their design choices in advance.
   - It needs a non-trivial algorithm, or its acceptance criteria can't be fully written down up front.
   - A lower tier already failed it (see [Escalation](#escalation)).
2. **Haiku**, when all of these are true:
   - It's a mechanical change that copies an existing pattern, or that updates a name, a constant, a config value, or docs.
   - It touches only a few files, and the brief doesn't leave design choices open.
   - The acceptance criteria are a short checklist.
3. **Sonnet** for everything else. This is the default.

Record each subtask's tier and the rule that chose it in the plan and the ledger.

### Escalation

When a worker reports `blocked` for a reason a stronger model could fix, or review goes two rounds without converging, escalate that subtask one tier, from Haiku to Sonnet or from Sonnet to Opus. Dispatch a new implementer at the higher tier with the original brief and a short summary of what the last worker tried and what review found. Don't escalate for open questions or missing tools: those go to the user. Escalate each subtask at most once per tier. An Opus subtask that fails is blocked.

## 1. Plan

1. Understand the task and read the code it touches. For a new feature, write its feature doc first with the `docs:writing-docs` skill if it's installed.
2. Split the work into subtasks. Each subtask is one reviewable change and becomes one layer of a PR stack, so order them bottom-up: a layer builds only on the layers below it. Aim for layers a reviewer can read in one sitting.
3. For each subtask, write down:
   - **Goal:** what it changes, in a sentence or two
   - **Scope:** the files or modules it may touch
   - **Acceptance criteria:** behavior and tests that show it's done
   - **Base:** the layer it builds on
   - **Branch:** its layer name, following the `git:branching` naming rules
   - **Model:** its tier from [Model tiers](#model-tiers), and the rule that chose it
4. Mark which subtasks can run in parallel: those that share a base and don't touch the same files.
5. Consult the advisor on the plan and its tiers.
6. Interactive: show the plan and confirm it with AskUserQuestion. Unattended: record it as a decision.

## 2. Write the ledger to the handoff file

The handoff plugin gives this session a handoff file at session start, and reads it back in after each context compaction. Write the ledger there:

- the goal, and a link to the feature doc
- the plan: each subtask with its goal, base, branch, and model tier
- each subtask's status (`pending`, `dispatched`, `in review`, `integrated`, or `blocked`) and its worker's agent ID, updated when an escalation replaces the worker
- decisions made and why, and open questions
- the next step

Update it at every status change, before anything else. After compaction, rebuild your state from it, the worker notes it lists, `git log`, and `gh stack view`, not from the summary. The task tools (TaskCreate, TaskUpdate) can show progress too, but the handoff file is what you resume from.

## 3. Set up the stack

Load the `gh-stack:gh-stack` skill and create the stack on a branch from an up-to-date `main`, as `git:branching` describes. Create each layer's branch when its subtask is ready to integrate, not before, so the stack only ever holds reviewed work.

## 4. Dispatch

Dispatch each subtask with the Agent tool, using this plugin's `implementer` agent type. It runs in its own git worktree, so parallel workers don't overwrite each other. Set the Agent tool's `model` parameter to the subtask's tier: `haiku`, `sonnet`, or `opus`. The implementer defaults to Sonnet when you leave it out. Run workers in the background, and dispatch all ready parallel subtasks in one message.

Give each implementer a self-contained brief. It starts cold and sees none of your conversation:

```
Goal: <goal>
Context: <what exists, why this change, links to the feature doc>
Scope: <files and modules it may touch>
Acceptance criteria: <list>
Base commit: <full sha of the layer below, or of main>
Work branch: <layer-branch>-work
Out of scope: <things it must not change>
```

Only dispatch a subtask once its base is integrated, so the base commit is final. Record each worker's agent ID in the ledger next to its subtask. The handoff plugin has every implementer write a note to `agents/<agent ID>.md` next to your handoff file, so you can find a worker's state after compaction.

Don't poll. Each background worker's result arrives as a notification. Meanwhile, review results that have already come in.

## 5. Review

For each worker's report:

1. Read its diff against the base commit (`git diff <base>..<work-branch>`) and check it against the acceptance criteria and scope.
2. Run the project's tests on the work branch. Run the `code-review` skill on the diff when it's available.
3. If anything needs changing, send the findings back to the same worker with SendMessage, so it keeps its context. After two rounds without converging, escalate the subtask as [Escalation](#escalation) describes, or treat it as blocked if it's already on Opus.
4. Move every assumption and open question from the report into the ledger. Interactive: ask the user about the open questions before integrating. Unattended: decide, and record the decision.

A blocked subtask blocks the subtasks above it in the stack. Interactive: ask the user how to proceed. Unattended: keep going with independent work, and report the blocked chain.

## 6. Integrate

1. Add the subtask's layer to the stack with `gh stack`, on top of its base.
2. Bring the worker's commits in with `git merge --ff-only <work-branch>`. If the base moved because a parallel sibling was integrated first, rebase the work branch onto the layer below (`git rebase <layer-below> <work-branch>`), rerun the tests, then merge. If the rebase conflicts in a way that isn't mechanical, send it back to the worker.
3. Delete the work branch, and remove its worktree with `git worktree remove`.
4. Update the ledger, then dispatch the subtasks this one unblocked.

## 7. Submit and report

Push the stack and open its PRs only if the user asked for PRs. Otherwise push the branches and say the stack is ready to submit. PR titles follow `git:commit-messages`, and the git plugin's hooks check them.

End with a report:

- each subtask: status, branch, PR if any, model tier, and any escalation
- what's blocked and why
- every assumption and decision, with who made it (you or a worker)
- interactive: open questions go to the user with AskUserQuestion, not into the report

Once the report is delivered, delete this session's handoff directory (the one holding the handoff file and `agents/`). The run is over, so its notes aren't needed. If you can't, the handoff plugin deletes it once it has been untouched for some days.

## Long runs

- Ask workers for short reports, and read their diffs rather than their transcripts, so your context holds the plan and not the details.
- Update the handoff file at every status change, since it's what you resume from after compaction.
- Workers inherit the plugins' hooks, so the code, testing, docs, and git checks apply to their edits. The code plugin passes them the coding conventions, and the preferences plugin tells them to report open decisions and missing tools back to you, since they can't ask the user.
