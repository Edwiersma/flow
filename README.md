# FLOW

A game-development workflow for [OpenCode](https://opencode.ai) that turns a plain-language idea into a reviewed, authorized, pushed game — with clear separation between the human who decides and the AI models that design, build, and review.

## Roles

| Role | Who | Responsibility |
| --- | --- | --- |
| **Designer** | You (the human) | Provides the brief, answers design questions, authorizes releases |
| **Architect** | AI design assistant (`ollama/qwen3-vl:30b-a3b-thinking`) | Designs the game, reviews implementations, recommends approval |
| **Coder** | Coding model (`ollama/qwen3-coder-next:latest`) | Implements the design, revises per review, runs release checks |

Every FLOW action is gated by contract checks in `scripts/flow.ps1`: a phase cannot be skipped, and pushing requires an Architect-approved HEAD with a clean tree.

## Install

Requirements: Windows PowerShell 5.1, Git (optional but recommended), [Ollama](https://ollama.com) with the two pinned models pulled.

1. Clone this repository as a folder named `flow` inside your OpenCode configuration directory:

   ```powershell
   git clone https://github.com/Edwiersma/flow "$env:USERPROFILE\.config\opencode\flow"
   ```

2. Link the slash commands (requires Developer Mode — Settings > Privacy & security > For developers — or an elevated shell):

   ```powershell
   & "$env:USERPROFILE\.config\opencode\flow\scripts\flow-commands.ps1"
   ```

   This creates a symbolic link in `~\.config\opencode\commands` for every command in `flow\commands`, so OpenCode discovers all ten `/flow-*` commands. Existing files are never touched unless you pass `-Force`.

3. In each game project, initialize FLOW:

   ```
   /flow-initialize
   ```

   This installs the project scaffolding (`.opencode\flow.json`, activation marker, handoff templates, AGENTS.md reference), configures `.gitignore` for cycle churn files, and asks you the role questions (your name as Designer).

## Commands

| Command | Role | What it does |
| --- | --- | --- |
| `/flow-initialize` | Coder | Initialize FLOW in the current project |
| `/flow-design <idea>` | Architect | Design the project from your description, e.g. `/flow-design a two-player pong game` |
| `/flow-build` | Coder | Implement the finalized and authorized design |
| `/flow-review` | Architect | Independently review the implementation against the design |
| `/flow-revise` | Coder | Revise the implementation to address review findings |
| `/flow-finalize` | Coder | Finalize an approved design and authorize implementation |
| `/flow-approve` | Architect | Authorize the exact reviewed implementation for release |
| `/flow-push` | Coder | Push the Architect-approved commit after independent release checks |
| `/flow-status` | Coder | Show the current FLOW phase and the next command |
| `/flow-next` | Coder | Archive the current cycle and start a new design revision |

## Pipeline

```
/flow-initialize
      |
/flow-design  -->  DESIGN.md (Architect drafts, Designer decides)
      |
/flow-build  -->  IMPLEMENTATION.md (Coder implements)
      |
/flow-review -->  RELEASE-REVIEW.md (Architect reviews) --> /flow-revise if needed
      |
/flow-finalize + /flow-approve  -->  design Authorized
      |
/flow-push   -->  guarded push (HEAD must equal the approved commit, tree clean)
      |
/flow-next   -->  archive the cycle, start a new revision
```

Design state lives in the tracked `DESIGN.md`; the cycle churn files (`IMPLEMENTATION.md`, `RELEASE-REVIEW.md`, `flow-state.json`, `flow.enabled`) are git-ignored by design.

## Repository layout

```
commands/    The ten /flow-* slash commands (source of truth)
scripts/     flow.ps1 (controller), flow-init.ps1 (self-installer),
             flow-commands.ps1 (command linker), flow-record.ps1,
             flow-next.ps1, flow-git-guard.ps1
templates/   AGENTS.md, flow.json, handoff/{DESIGN,DESIGN-PROMPTS,
             IMPLEMENTATION,RELEASE-REVIEW}.md
```

The scripts derive all paths from their own location (`$PSScriptRoot`); nothing is hard coded.