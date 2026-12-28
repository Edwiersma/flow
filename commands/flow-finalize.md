---
description: Finalize an approved project design and authorize implementation
model: ollama/qwen3-coder-next:latest
---

FLOW status:

!`powershell -NoProfile -File C:/Users/edwiersma/.config/opencode/flow/scripts/flow.ps1 -Action Status`

If the status shows an error, report it and stop. If `DesignStatus` is not `READY_FOR_REVIEW`, report the current status and stop.

Read `.opencode/flow/AGENTS.md` once for the shared rules. Execute only the FINALIZE phase.

1. Read `.opencode/handoff/DESIGN.md`.
2. Show the user the revision, a short summary, and any open questions. Ask whether they approve this revision and authorize its implementation, then end your turn and wait. Silence or general satisfaction is not approval.
3. If they do not approve, change nothing and stop.
4. After explicit approval, call the shell tool to run this. It records the approval in both documents and seals the design, so do not edit them yourself:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow-record.ps1" -Action Finalize`

5. If it reports an error, show it and stop. Otherwise report the `DesignStatus` it returned. The next command is `/flow-build`, in a new session.

After sealing, do not change `DESIGN.md`. Do not write application code, commit, or push.
