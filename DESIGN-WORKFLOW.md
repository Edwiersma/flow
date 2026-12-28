# Producer-Coder Spawning Workflow

## Overview

This workflow allows a single user session to switch between design (producer) and implementation (coder) phases by spawning subagents with different models, without requiring both models to be loaded simultaneously.

## Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                        User Session                                 │
│                        (Qwen-3-VL-30B-A3B)                          │
│                                                                     │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │  Producer Role: Design Phase                                  │  │
│  │  - Asks questions to gather requirements                      │  │
│  │  - Fills DESIGN.md                                            │  │
│  │  - Reviews implementation against design                      │  │
│  │  - Approves release                                          │  │
│  └───────────────────────────────────────────────────────────────┘  │
│                              │                                      │
│                              │ Spawns subagent when design is ready
│                              ▼                                      │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │  Coder Subagent (Qwen3-Coder-Next)                            │  │
│  │  - Implements the design                                      │  │
│  │  - Writes code, runs tests                                    │  │
│  │  - Commits changes                                           │  │
│  └───────────────────────────────────────────────────────────────┘  │
│                              │                                      │
│                              │ Returns to producer for review
│                              ▼                                      │
│  ┌───────────────────────────────────────────────────────────────┐  │
│  │  Producer reviews and approves                                │  │
│  └───────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────┘
```

## How It Works

### 1. Design Phase (Producer)
- User provides initial idea: `/flow-produce I want to build a puzzle game`
- Producer (Qwen-3-VL-30B-A3B) asks clarifying questions
- Producer fills DESIGN.md section by section
- Producer validates the design

### 2. Handoff to Coder
- When DESIGN.md is finalized (`FINALIZED` status)
- Producer calls: `subagent { agent: "general", model: "ollama/qwen3-coder-next:latest", description: "Implement design", prompt: "Implement the design in .opencode/handoff/DESIGN.md" }`
- Subagent runs in parallel with Qwen3-Coder-Next

### 3. Implementation Phase (Coder Subagent)
- Coder reads DESIGN.md and IMPLEMENTATION.md templates
- Implements the design
- Writes to source files
- Runs tests
- Commits changes

### 4. Review Phase (Producer)
- Coder returns results to producer session
- Producer reviews implementation
- Runs `/flow-review` if needed
- Approves or requests changes

## Benefits

1. **Single User Session** - User only manages one session
2. **No Model Loading Conflicts** - Models are loaded on-demand
3. **Proper Role Separation** - Producer focuses on design, coder on implementation
4. **Subagent Isolation** - Each subagent runs independently with its own model
5. **Context Preservation** - Designer context is maintained across handoffs

## Key Commands

| Command | Model | Role |
|---------|-------|------|
| `/flow-produce` | Qwen-3-VL-30B-A3B | Design, review, approval |
| `/flow-build` (via subagent) | Qwen3-Coder-Next | Implementation |
| `/flow-review` (via subagent) | Qwen-3-VL-30B-A3B | Independent review |
| `/flow-approve` | Qwen-3-VL-30B-A3B | Release authorization |

## Session Management

### Producer Session
- Main session where user interacts
- Model: Qwen-3-VL-30B-A3B
- Handles: design, review, approval, handoff

### Coder Subagent
- Spawned by producer when needed
- Model: Qwen3-Coder-Next
- Handles: implementation only
- Returns results to producer session

### Review Subagent
- Spawned by producer when needed
- Model: Qwen-3-VL-30B-A3B
- Handles: independent review against design
- Returns findings to producer session

## Usage Example

```
User: /flow-produce I want to build a puzzle game where players draw with magic

Producer: What's the target audience?
User: Ages 13-25 who enjoy creative puzzle games

Producer: What's the core mechanic?
User: Players draw water-based abilities to solve environmental puzzles

[Producer fills DESIGN.md]

Producer: Design ready for implementation. Spawning coder subagent...

[Subagent with Qwen3-Coder-Next reads DESIGN.md and implements]

Subagent: Implementation complete. Ready for review.

Producer: Running /flow-review...
[Subagent with Qwen-3-VL-30B-A3B reviews implementation]

Producer: Implementation approved. Running /flow-approve...
[Approval recorded]

Producer: Ready to push. Next: /flow-push
```

## Technical Implementation

### Spawning a Subagent

```javascript
await tools.subagent({
  agent: "general",
  model: "ollama/qwen3-coder-next:latest",
  description: "Implement design",
  prompt: "Implement the design from .opencode/handoff/DESIGN.md"
});
```

### Subagent Returns

The subagent runs independently and returns results to the parent session:

```
<background-result kind="subagent">
Subagent completed implementation. Files changed: Game.cs, Levels.cs
Tests passed: 15/15
</background-result>
```

## Model Switching Strategy

1. **Producer loads first** - Qwen-3-VL-30B-A3B handles design phase
2. **Producer spawns coder** - Subagent loads Qwen3-Coder-Next
3. **Producer waits for subagent** - Parent session pauses until subagent completes
4. **Producer returns to active** - Coder session ends, producer resumes

The OpenCode background service manages model loading/unloading automatically between subagents.
