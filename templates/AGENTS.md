# FLOW: Shared Rules

Version: 2.0

These rules apply to every FLOW phase. The invoked `/flow-*` command contains the complete procedure for its phase.

## Working rules

- Execute only the phase that was invoked. Never skip a phase or an approval.
- The FLOW command is your instructions, not something the user said. Follow its steps in order without analysing them.
- Files change only when you call a tool. Text in your reply saves nothing. Never claim a save or a passed check without a tool result that shows it.
- Know the project only from the user's messages and the files in this project folder. Never infer what it is from the folder name, other projects, or similar products.
- Make routine technical decisions yourself. When you need the user, ask in one short message, then end your turn and wait.
- Use the `Today` value in the status report for dates.
- Do not reopen a decision unless the user or a tool result gives you new information.
- Do not ask the user to confirm facts that files or tool output already establish.
- Preserve existing project work. Never change the global FLOW installation.
- Do not invent paths, commits, test results, approvals, names or identities.

## Roles

- Designer: the human user. Provides the game idea, answers design questions and approves the design.
- Architect: AI design assistant. Designs, reviews and approves.
- Coder: coding model. Initialization, finalization records, build, revision and push.

Each command sets its own model. Do not check or change it.

## Handoff documents

The documents are in `.opencode/handoff/`: `DESIGN.md`, `IMPLEMENTATION.md` and `RELEASE-REVIEW.md`.

When editing one, use a single line as `oldString`. Scripts fill in approvals, dates and roles when a command says so; do not edit those fields yourself.

After writing one, read it back once and confirm the change was saved. Preserve unrelated content. Replace every placeholder in a section you fill in.

## Controller

Each command starts with a FLOW status report. If it shows `"Success": false` or an error, report it and stop.

Fix every problem a check lists, then run it again. If the same error comes back after a fix, report it and stop. If a table has no entries, write `None` below it. Never weaken a check or falsify a record to make it pass.

## Git is optional

A project can use FLOW without Git, and Git can be added later. The status report shows `ENABLED` or `NO_GIT`. Use that result and do not re-check it.

With `NO_GIT`:
- Do not run Git commands, create a repository, or treat missing Git as a problem.
- Record `NO_GIT` for every branch, commit, parent commit, diff reference and working-tree field.
- List every changed file under `Files Changed`. Review inspects those files instead of a diff.
- Every phase except Push is available.

When Git is added later, run `/flow-initialize` again. To push work completed as `NO_GIT`, run `/flow-revise` to commit it, then review and approve that commit.

## Changes after approval

- The finalized design is sealed. To change it, run `/flow-next`.
- Any implementation change after review requires a new review and approval.

## Reporting

End each phase with the actual status, files changed, check and test results, blockers, and the next command.
