---
description: Push the exact Architect-approved commit after independent release checks
model: ollama/qwen3-coder-next:latest
---

FLOW status:

!`powershell -NoProfile -File C:/Users/edwiersma/.config/opencode/flow/scripts/flow.ps1 -Action Status`

If the status shows an error, report it and stop. If `Git` is `NO_GIT`, explain that pushing needs a Git repository and a remote, and that existing work must then go through `/flow-revise`, `/flow-review` and `/flow-approve`. Then stop.

Read `.opencode/flow/AGENTS.md` once for the shared rules. You are the Developer. Execute only the PUSH phase.

The push guard makes every safety check. Never run `git push` yourself, and never amend, rebase, reset or force push.

1. Run `git remote -v` and `git branch --show-current`. If there is no remote, tell the user to add one and stop. If there are several, ask which to use and end your turn.
2. Run the guard without pushing, using the actual remote and branch:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow-git-guard.ps1" -Remote <remote> -Branch <branch>`

   If it is blocked, report the exact reason and stop.

3. Show the user the remote, URL, branch and commit that the guard printed. Ask whether to push that commit, then end your turn and wait.
4. Only after the user confirms, run:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow-git-guard.ps1" -Remote <remote> -Branch <branch> -Execute -Confirmed`

5. Report success only if the guard prints `PUSH VERIFIED`. The next command is `/flow-next`.
