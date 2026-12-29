---
description: Implement the finalized and authorized project design
model: ollama/qwen3-coder-next:latest
---

FLOW status:

!`& "$env:USERPROFILE\.config\opencode\flow\scripts\flow.ps1" -Action Status`

If the status shows an error, report it and stop.

Read `.opencode/flow/AGENTS.md` once for the shared rules. You are the Coder. Execute only the BUILD phase.

1. Before changing any source file, run:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow.ps1" -Action BuildCheck`

   If it fails, report the error and stop.

2. Read `DESIGN.md` and `IMPLEMENTATION.md` in `.opencode/handoff/`. Set the implementation status to `IN_PROGRESS` and fill in `2. Design Understanding` and `3. Implementation Plan`.
3. Implement only the authorized scope. If the design must change, stop and explain why. Do not edit `DESIGN.md`.
4. Run the relevant tests. Record the actual commands, results, changed files, deviations and outstanding issues.
5. Record the Git evidence:
   - With `ENABLED`: run `git status`, stage the authorized changes and the FLOW files it shows, and commit locally. Never stage secrets or unrelated files; if any are present, ask the user and end your turn. Confirm that `git status --porcelain` prints nothing. Then record the branch, full commit hash and diff reference, and set `Working tree clean` to `YES`. The FLOW churn files (`.opencode/handoff/IMPLEMENTATION.md`, `.opencode/handoff/RELEASE-REVIEW.md`, `.opencode/flow-state.json`, `.opencode/flow.enabled`) are ignored by `.gitignore`; do not force-add them. `DESIGN.md` stays tracked.
   - With `NO_GIT`: skip Git and record `NO_GIT` in every Git Evidence field.
6. Complete sections 10 and 12, set the status to `READY_FOR_REVIEW`, and run:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow.ps1" -Action ReviewCheck`

7. Report the result. The next command is `/flow-review`.

Do not review, approve, or push the implementation.
