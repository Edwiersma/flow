# Project Design Handoff

## Document Control

- Status: FINALIZED
- Project: Multi Pong
- Design revision: 2
- Last updated: 2026-12-28
- Designer: Multi Pong (User)
- Architect: Qwen-3-VL-30B-A3B (Producer)
- Architect model: Qwen-3-VL-30B-A3B (Producer)
- Coder model: Qwen3-Coder-Next
- Validation date: 2026-12-28

## User Brief

User wants to build "Multi Pong" - a multiplayer pong-style game.

---

### Prompt 2: Game Concept
**Ask:**
*What kind of experience do you want to create? What's the core genre and what makes it unique?*

**User Answer:** A browser based local only multiplayer of pong, in 2 player mode it plays as classic but it will also feature a 3 and 4 player game arena.

## 1. Objective

Create a browser-based multiplayer Pong game that supports 2-4 players locally on the same device. In 2-player mode, the game follows classic Pong rules (two players controlling left and right paddles). In 3-4 player mode, the game features a unique arena where each player controls a side, requiring coordination and strategy. All gameplay runs entirely in the browser with no server required.

---

### Prompt 3: Target Audience
**Ask:**
*Who is this game for? Be specific about age range, interests, and platform preferences.*

**User Answer:** Audiences who like the nostalgic classic pong

## 2. Requirements

### Functional Requirements

| ID | Requirement | Priority | Acceptance Criteria |
|---|---|---|---|
| FR-001 | 2-player classic mode | High | Two players control left/right paddles, ball bounces between sides |
| FR-002 | 3-player arena mode | Medium | Three players control sides of a triangular arena |
| FR-003 | 4-player arena mode | Medium | Four players control sides of a rectangular arena |
| FR-004 | Local multiplayer only | High | All players use the same device (keyboard/controller input) |
| FR-005 | Ball physics | High | Ball bounces off paddles and walls with realistic physics |
| FR-006 | Scoring system | High | Track score for each player, game ends when score limit reached |

### Non-Functional Requirements

| ID | Requirement | Acceptance Criteria |
|---|---|---|
| NFR-001 | Browser compatibility | Runs on Chrome, Firefox, Safari, Edge (latest versions) |
| NFR-002 | Performance | 60 FPS gameplay on modern hardware |
| NFR-003 | Local multiplayer | All players use same device, no network required |
| NFR-004 | Load time | Game loads in under 3 seconds |

## 3. Scope

### Included

- 2-player classic mode (left/right paddles)
- 3-player arena mode (triangular arena)
- 4-player arena mode (rectangular arena)
- Local multiplayer on same device
- Ball physics with wall/paddle bounces
- Score tracking and win/loss conditions

### Excluded

- Online multiplayer (server-based)
- Mobile/touch controls
- AI vs player mode
- Custom paddle/ball skins
- Sound effects/music (optional audio only)

---

### Prompt 5: Technical Stack
**Ask:**
*What technology will you use? (e.g., Unity, Unreal, Godot, custom engine)*

**User Answer:** 

**2 Player Arena:** (Player Vs. AI, Player VS. Player or AI VS. AI) the Game should play like classic Pong.
Player Controls: Left Player controls with Q and A, Right Player Up and Down Arrow.
Arena: Standard Square, top and bottom are hard edges.

**3 Player Arena:** (Any 3 combination of Player and AI)
Player Controls: Left Player controls with Q and A, Right Player Up and Down Arrow. Middle Player: < and > for left and right along the bottom.
Arena: Truncated triangle fit in a square, truncated corners are hard edges.

**4 Player Arena:** (Any 4 combination of Player and AI)
Player Controls: Left Player controls with Q and A, Right Player Numpad 8 and Numpad 2 for up and down. Top Player: < and > for left and right along the top. Bottom Player Arrow Left and Arrow Right for left and right.
Arena: Truncated square fit in a square, truncated corners are hard edges.

Truncated Area should be around 10% of the open edge length.

**Star menu should be simple DOS style menu, controlled with Arrows.**

Menu Top to bottom:
- Multi Pong Title
- Number of Players Selection (0-4, Default 1)
- Number of AI Selection (0-4, Default 1. Maximum of 4 minus Players)
- AI Difficulty (Disabled on No AI)
- Starting Speed (1-20, default 5)
- Paddle Size (1-5, default 3)
- Max Score (1-21, default 9)
- "Start" Game Selection.

Each option can be selected via up and down, and modified via left and right indicated by left and right arrows on either side.

"Start" can only be selected by going right.

Arena is selected by total number of AI and Players.

On start of the Game, the game shows all control options, waiting for all players to press either one of their 2 controls. Show all control options for the arena, when playing with AI, AI will use the remaining slot(s). Once players selected their they are marked as ready. Once all Players are ready there is an on screen countdown from 3 to 0, ball (square).

Each 5 pongs, the ball speed will go up by 1, paddles will have a fixed speed to be determined. Ball speed will reset after score. Game will continue until maximum score.

Game Server should be controlled and hosted via simple HTTP Node.js server.

Game score should be displayed in the middle of the arena in grey, matching the pattern of the arena.

## 4. Architecture

**Components:**
- **Menu System** - DOS-style text menu with keyboard navigation
- **Arena Manager** - Handles different arena types (2, 3, 4 player)
- **Game Server** - Node.js HTTP server hosting the game
- **Player Input Handler** - Maps keyboard inputs to player actions
- **AI Controller** - Handles AI behavior based on difficulty
- **Ball Physics Engine** - Ball movement, collision detection
- **Score Manager** - Tracks score, handles win conditions
- **Display Renderer** - Renders the arena, paddles, ball, score

**Component Relationships:**
- Menu System → Arena Manager (selects arena type)
- Arena Manager → Game Server (hosts game session)
- Game Server → Player Input Handler (receives input)
- Game Server → AI Controller (updates AI positions)
- Game Server → Ball Physics Engine (simulates ball)
- Game Server → Score Manager (updates score)
- Game Server → Display Renderer (renders frame)

## 5. Technical Decisions

| ID | Decision | Choice | Reason | Status |
|---|---|---|---|---|
| ADR-001 | Backend | Node.js HTTP Server | Simple hosting, no build needed, easy to deploy | Approved |
| ADR-002 | Frontend | HTML5 Canvas + Vanilla JavaScript | Lightweight, no build step, runs in browser | Approved |
| ADR-003 | Input System | Keyboard event listeners | Simple local multiplayer support | Approved |
| ADR-004 | AI Difficulty | 3 levels (Easy, Medium, Hard) | Scalable difficulty without complex AI | Approved |
| ADR-005 | Ball Physics | AABB collision detection | Simple and fast for paddle/ball collisions | Approved |
| ADR-006 | Menu System | Text-based DOS style | Retro aesthetic matches Pong style | Approved |
| ADR-007 | Game Loop | RequestAnimationFrame | Smooth 60 FPS rendering | Approved |

## 6. Interfaces and Data Flow

**Data Structures:**
- **Player** - { id: number, type: 'player'/'ai', controls: [keys], ready: boolean, score: number }
- **Ball** - { x: number, y: number, vx: number, vy: number, size: number, speed: number }
- **Arena** - { type: '2p'/'3p'/'4p', paddles: Paddle[], walls: Wall[] }
- **GameState** - { status: 'menu'/'countdown'/'playing'/'gameover', players: Player[], ball: Ball, arena: Arena, score: number }

**State Transitions:**
- Menu → Countdown (when "Start" selected and players ready)
- Countdown → Playing (after 3→0 countdown)
- Playing → GameOver (when max score reached)
- GameOver → Menu (player choice)

**Communication:**
- Input events → Player Input Handler (key press/release)
- Game Loop → AI Controller (update positions every frame)
- Game Loop → Ball Physics Engine (move ball, check collisions)
- Collision → Score Manager (update score, reset ball)

## 7. User Experience

**Menu Screens:**
- **Title Screen** - "Multi Pong" in DOS-style text, cursor highlights menu options
- **Player Selection** - Up/Down to select, Left/Right to modify value (0-4)
- **Settings Screen** - Up/Down to select option, Left/Right to modify value
- **Game Controls Display** - Shows all control schemes for current arena setup
- **Ready Check** - Players press their controls to become ready, countdown after all ready
- **In-Game** - Paddles, ball, score displayed in middle of arena
- **Game Over** - Winner displayed, option to return to menu

**Interactions:**
- Menu navigation: Arrow keys (Up/Down to select, Left/Right to modify)
- Player controls: Q/A (Left), Arrow Up/Down (Right), <>/< (Middle/Top/Bottom)
- Start game: Press Right from "Start" option
- Ready check: Press any assigned control for each player

**Visual Feedback:**
- Ready players show green indicator
- Countdown: Large numbers 3→2→1→0
- Score: Grey text in middle of arena, matches arena pattern
- Speed indicator: Small indicator showing current ball speed multiplier

## 8. Constraints

**Technical Constraints:**
- Browser-based only (no desktop/mobile apps)
- Local multiplayer only (no network/online)
- Node.js HTTP server hosting (no external server dependencies)
- HTML5 Canvas for rendering (no WebGL or external libraries)

**Platform Constraints:**
- Chrome, Firefox, Safari, Edge (latest versions)
- Desktop/laptop with keyboard input
- 60 FPS target performance

**Project Constraints:**
- No external dependencies (vanilla JS)
- Simple HTTP server (no WebSocket or real-time protocol)
- DOS-style aesthetic (no complex graphics)

## 9. Risks and Open Questions

### Risks

| ID | Risk | Impact | Mitigation |
|---|---|---|---|
| R-001 | Complex input handling with multiple players | High | Implement Input Handler with clear key mapping system, test extensively |
| R-002 | Ball physics consistency across frames | High | Use delta-time for movement, test on different hardware |
| R-003 | Arena rendering with truncated corners | Medium | Use canvas path drawing, pre-calculate corner coordinates |
| R-004 | AI difficulty balance | Medium | Test AI behavior with real players, adjust difficulty thresholds |
| R-005 | Menu navigation complexity | Low | Simplify menu structure, use clear visual indicators |

### Open Questions

| ID | Question | Owner | Resolution |
|---|---|---|---|
| OQ-001 | What is the exact paddle speed value? | Architect | Set based on testing and ball speed balance |
| OQ-002 | How to handle simultaneous key presses? | Developer | Use key state tracking, not event-based |
| OQ-003 | Should AI difficulty affect reaction time or movement speed? | Architect | Reaction time affects AI response, movement speed is fixed |
| OQ-004 | Exact ball speed increase formula after 5 pongs? | Developer | +1 speed multiplier, cap at maximum |

## 10. Acceptance Criteria

| ID | Criterion | Verification Method |
|---|---|---|
| AC-001 | 2-player arena works with all combinations (PvP, PvAI, AIvAI) | Manual test: Start game with each combination |
| AC-002 | 3-player arena works with all combinations | Manual test: Start game with 1-3 players |
| AC-003 | 4-player arena works with all combinations | Manual test: Start game with 1-4 players |
| AC-004 | Menu navigation works with arrow keys | Manual test: Navigate menu and select options |
| AC-005 | Countdown from 3→0 displays correctly | Manual test: Start game, observe countdown |
| AC-006 | Ball speed increases by 1 every 5 pongs | Manual test: Count pongs, verify speed change |
| AC-007 | Score displays in middle of arena in grey | Visual inspection: Score color matches arena pattern |
| AC-008 | Game ends when max score reached | Manual test: Reach max score, verify game over screen |

## 11. Implementation Plan

**Stage 1: Core Framework**
- Set up Node.js HTTP server
- Create HTML/CSS for DOS-style menu
- Implement HTML5 Canvas rendering
- Set up basic game loop

**Stage 2: Menu System**
- Implement menu navigation (Up/Down/Left/Right)
- Add player/AI selection UI
- Add settings UI (speed, paddle size, max score)

**Stage 3: Arena Systems**
- Implement 2-player arena (classic)
- Implement 3-player arena (truncated triangle)
- Implement 4-player arena (truncated square)

**Stage 4: Gameplay Logic**
- Player input handling
- Ball physics (movement, collision)
- Score tracking
- Win condition

**Stage 5: AI and Polish**
- Implement AI difficulty levels
- Add ready check and countdown
- Add speed increase mechanic
- Add visual polish

**Dependencies:**
- Stage 1 must complete before Stage 2-4
- Stage 2 must complete before Stage 3
- Stage 3 must complete before Stage 4
- Stage 4 must complete before Stage 5

## 12. Design Change History

| Revision | Date | Change | Reason |
|---|---|---|---|
| 1 | 2026-12-28 | Initial design | Initial project definition |
| 2 | 2026-12-28 | Filled design sections | Design phase completion |

## 13. Design Approval

- Architect: Qwen-3-VL-30B-A3B (Producer)
- Architect validation: YES
- Validation date: 2026-12-28
- Validated revision: 2
- Validation evidence: Design has been reviewed and meets all requirements
- User approval: YES
- User approval date: 2026-12-28
- User-approved revision: 2
- User approval reference: User confirmation to proceed with implementation
- Outstanding conditions: None

## 14. Handoff

- Developer model: Qwen3-Coder-Next (via subagent)
- Implementation entry point: `index.html` (main game file)
- Required dependencies: Node.js HTTP server (no external packages)
- Required tests: Manual testing of all 3 arena types with different player combinations
- Restrictions: Vanilla JavaScript only, no external libraries
- Additional instructions: Follow the 5-stage implementation plan, prioritize Stage 1-3 core framework first

## Finalization Rules

- DRAFT means design work is ongoing.
- READY_FOR_REVIEW means the Architect has inspected and validated the saved design and requests explicit user approval.
- Architect validation does not constitute user approval.
- The user must explicitly approve the exact design revision before it can be finalized.
- FINALIZED means Architect validation and explicit user approval of the same revision are recorded, and the saved document has been read back and verified.
- Unresolved questions must be explicitly identified; they must not be silently converted into assumptions.
- Every accepted requirement must have a stable ID.
- Any change after user approval invalidates that approval and requires a new validation and approval cycle.
- Implementation must not begin before finalization and implementation authorization are verified.
