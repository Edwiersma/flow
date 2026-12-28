---
description: Archive the current FLOW cycle and start a new design revision
model: ollama/qwen3-coder-next:latest
---

FLOW status:

!`powershell -NoProfile -File C:/Users/edwiersma/.config/opencode/flow/scripts/flow.ps1 -Action Status`

If the status shows an error, report it and stop.

Execute only the NEXT phase.

1. Preview the change from the project root:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow-next.ps1"`

2. Show the user the current statuses and the preview. If the current work is unfinished or not pushed, say so. Ask whether to continue, then end your turn and wait.
3. Only after the user confirms, run:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow-next.ps1" -Confirmed`

4. Report the new revision and archive folder. The next command is `/flow-design`.

Do not edit the handoff documents yourself, change application files, commit, or push.
