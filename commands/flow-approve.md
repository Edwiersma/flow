---
description: Authorize the exact reviewed implementation for release
model: ollama/qwen3-vl:30b-a3b-thinking
---

Files change only when you call a tool; text in your reply saves nothing. Never claim a save or a passed check without a tool result that shows it.

FLOW status:

!`powershell -NoProfile -File C:/Users/edwiersma/.config/opencode/flow/scripts/flow.ps1 -Action Status`

If the status shows an error, report it and stop. If `ReviewStatus` is not `READY_FOR_APPROVAL`, report the current status and stop.

Read `.opencode/flow/AGENTS.md` once for the shared rules. You are the Architect. Execute only the APPROVE phase. The review is already complete, so do not repeat it.

1. Run:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow.ps1" -Action ReviewResultCheck`

   If it fails, report the error and stop.

2. Read `.opencode/handoff/RELEASE-REVIEW.md`. Stop if a blocking finding is still open.
3. Call the shell tool to run this. It records the approval and checks it, so do not edit the document yourself:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow-record.ps1" -Action Approve`

4. If it reports an error, show it and stop.
5. Report the approved commit. The next command is `/flow-push` with Git, or `/flow-next` without it.

Do not change application files, commit, or push.
