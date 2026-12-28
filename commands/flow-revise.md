---
description: Revise the implementation to address review findings
model: ollama/qwen3-coder-next:latest
---

FLOW status:

!`powershell -NoProfile -File C:/Users/edwiersma/.config/opencode/flow/scripts/flow.ps1 -Action Status`

If the status shows an error, report it and stop.

Read `.opencode/flow/AGENTS.md` once for the shared rules. You are the Developer. Execute only the REVISE phase.

1. Read all three documents in `.opencode/handoff/` and list the findings that need correction. If there are none, continue only when Git was added after the work was completed as `NO_GIT`, so that the work can be committed.
2. If a finding needs a design or scope change, stop and tell the user to run `/flow-next`. Do not edit `DESIGN.md`.
3. In `RELEASE-REVIEW.md`, set `Review status` to `NOT_REVIEWED` and `Decision` to `PENDING`. Keep the findings. Any earlier approval is no longer valid.
4. Correct the findings within the authorized scope. Run the relevant tests.
5. Record how each finding was resolved, the changed files, and the actual test results in `IMPLEMENTATION.md`.
6. Record the Git evidence:
   - With `ENABLED`: run `git status`, stage the authorized changes and the FLOW files it shows, and commit locally. Never stage secrets or unrelated files; if any are present, ask the user and end your turn. Confirm that `git status --porcelain` prints nothing. Then record the branch, new full commit hash and diff reference, and set `Working tree clean` to `YES`.
   - With `NO_GIT`: skip Git and record `NO_GIT` in every Git Evidence field.
7. Set the implementation status to `READY_FOR_REVIEW` and run:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow.ps1" -Action ReviewCheck`

8. Report the result. The next command is `/flow-review`.

Do not review, approve, or push the implementation.
