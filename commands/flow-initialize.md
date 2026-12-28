---
description: Initialize FLOW in the current project
model: ollama/qwen3-coder-next:latest
---

Initialize or repair FLOW in the current project. Execute only this phase.

1. Inspect the project's existing files.
2. Tell the user what will happen, ask for confirmation, then end your turn and wait:
   - Missing FLOW files are created under `.opencode/`.
   - A FLOW reference is added to the root `AGENTS.md` if it is missing.
   - An outdated `.opencode/flow/AGENTS.md` is updated, and the old copy is kept.
   - All other existing files are preserved.
3. After the user confirms, run in PowerShell:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow-init.ps1" -ProjectPath (Get-Location).Path -Confirmed`

4. Verify the result:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow.ps1" -Action Validate`

5. Report what was created, updated and preserved.

Git is optional. If the project has no repository, continue without it. Tell the user they can add Git later and run `/flow-initialize` again. Do not create a repository unless the user asks.

Do not change the global FLOW installation or begin another phase.
