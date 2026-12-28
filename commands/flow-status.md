---
description: Show the current FLOW phase and the next command
model: ollama/qwen3-coder-next:latest
---

FLOW status:

!`powershell -NoProfile -File C:/Users/edwiersma/.config/opencode/flow/scripts/flow.ps1 -Action Status`

Report the design, implementation and review statuses, whether Git is in use, and the next command. If the status shows an error, report it.

Do not run other tools, change files, or begin a phase.
