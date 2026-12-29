---
description: Initialize FLOW in the current project
model: ollama/qwen3-coder-next:latest
---

Initialize or repair FLOW in the current project. Execute only this phase.

FLOW runs from the global install at `$env:USERPROFILE\.config\opencode\flow`. The FLOW repository is the source of truth for the scripts and templates: running `flow-init.ps1` refreshes the global copy from the repository, so the first run on a new machine needs no prior installation.

1. Check that the global installer exists:

   `Test-Path "$env:USERPROFILE\.config\opencode\flow\scripts\flow-init.ps1"`

   If it is missing, this is the first run on this machine. Tell the user to open a terminal in the FLOW repository and run `scripts\flow-init.ps1 -ProjectPath <project> -Confirmed` once, then copy the repository's `commands\flow-*.md` files into `$env:USERPROFILE\.config\opencode\commands`. Then run `/flow-initialize` again. Do not create the global files yourself.
2. Inspect the project's existing files.
3. Tell the user what will happen, then ask in one short message and end your turn and wait:
   - Their confirmation to initialize.
   - The name to record as the Designer. The Designer is the human user: they provide the game idea, answer the design questions and approve the design.
   - Confirm the role models: the Architect (AI design assistant) is `ollama/qwen3-vl:30b-a3b-thinking` and the Coder (coding model) is `ollama/qwen3-coder-next:latest`. These models are pinned in the FLOW repository (command frontmatter and `scripts\flow-record.ps1`). If the user wants different models, that is a change to the FLOW repository, not to this project; do not record model names in project files.
   - The global FLOW scripts and templates are refreshed from the FLOW repository.
   - Missing FLOW files are created under `.opencode/`.
   - With Git: the project `.gitignore` lists the FLOW churn files, and any tracked churn files are untracked. `DESIGN.md` stays tracked.
   - FLOW commands are copied from `$env:USERPROFILE\.config\opencode\commands` into the project's `.opencode\commands`.
   - A FLOW reference is added to the root `AGENTS.md` if it is missing.
   - An outdated `.opencode/flow/AGENTS.md` is updated, and the old copy is kept.
   - All other existing files are preserved.
4. After the user confirms, run in PowerShell:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow-init.ps1" -ProjectPath (Get-Location).Path -Confirmed`

5. Verify the result:

   `& "$env:USERPROFILE\.config\opencode\flow\scripts\flow.ps1" -Action Validate`

6. Record the Designer name the user gave you: edit `.opencode/handoff/DESIGN.md` and set the `- Designer:` field in `## Document Control` to their name. If the field already had a name, keep it unless the user gave a new one. Read the file back once to confirm it was saved.
7. Report what was created, updated and preserved. If the report says no commands were synced, tell the user to copy the refactored commands to the global commands folder and run `/flow-initialize` again.

Git is optional. If the project has no repository, continue without it. Tell the user they can add Git later and run `/flow-initialize` again. Do not create a repository unless the user asks.

Do not edit global FLOW files yourself; `flow-init.ps1` maintains them. Do not begin another phase.