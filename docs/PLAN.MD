# DS5Bridge — Project Plan

## What this is

A DualSense (PS5 controller) command center for driving AI coding agents (Claude Code, and
agent-agnostic where possible) on macOS. Physical controller as input (navigation, approvals,
effort control), light bar + haptics as ambient status output, a native-feeling Cockpit UI as
the visual layer.

**Positioning:** OpenAI shipped "Codex Micro," a $230 limited-run boutique keypad (Work Louder)
with illuminated agent-status keys, a reasoning-effort dial, and a workflow joystick — tied
specifically to Codex/ChatGPT desktop app. This project is the free, open-source, agent-agnostic
answer: repurpose a controller most people already own instead of buying new hardware.

## Core model

```
Project  (one git repo, one cwd)
  └── Milestone  ("Auth system", "Dashboard UI", ...)  ← pilot approves when done
        ├── Task  (one agent session)
        ├── Task
        └── Task
```

State is persisted to `project-state.json` in the target project's directory.
The AI decomposes high-level goals into milestone tasks; the pilot reviews them before
agents start. Up to 3 tasks run concurrently by default.

## Architecture

```
DualSense (Bluetooth or USB-C)
      │  (GameController framework — native, no HID parsing)
      ▼
SwiftUI macOS app  ──────────────────────────────►  Light bar / haptics (GCController outputs)
      │
      │  full ProjectState snapshots over local WebSocket (ws://localhost:8765)
      ▼
TypeScript backend  (ProjectOrchestrator + claude-agent-sdk)
      │
      │  query() sessions, per-task approval gates, auto-scheduler
      ▼
Claude Code agent sessions
      │
      ▼
Git repo(s) being worked on
```

Key decisions:
- **SwiftUI**, not a browser app — native feel, native GCController support, no HID plumbing
- **Full-snapshot wire protocol** — backend sends complete `ProjectState` JSON on every mutation;
  Swift is a thin render client, never computes derived state
- **Per-task approval gates** — each `RunningSession` owns its own gate; two blocked agents
  don't interfere with each other (fixes the single-global-gate bug from the earlier prototype)
- **AI milestone decomposition** — single `anthropic.messages.create` call (claude-haiku) breaks
  a high-level goal into 3–6 concrete tasks; pilot reviews before agents run
- **`project-state.json` persistence** — state survives backend restarts; running/blocked tasks
  reset to queued on startup so they can be rescheduled cleanly

**Note on INPUT approach:** An earlier prototype used raw HID access (`hidapi` + manual byte-offset
parsing). That approach is scrapped. `GCDualSenseGamepad` exposes all inputs and outputs
(buttons, sticks, triggers, touchpad, light bar, haptics) with zero HID parsing. The archive/
learning-notes code is kept for reference only.

## Controller mapping

| Input | Action | Context |
|---|---|---|
| Touchpad swipe L/R | Navigate tasks in card strip | Always |
| Touchpad click | (reserved for expand/collapse focus zone) | — |
| ✕ (Cross) | Approve / confirm plan / confirm action sheet selection | Contextual |
| ○ (Circle) | Deny / cancel / dismiss sheet | Contextual |
| △ (Triangle) | Open action sheet | Always |
| □ (Square) | Interrupt focused task OR dismiss done card | Task focused |
| R1 | Jump to next blocked/error task | Always |
| L1 | Jump to prev blocked/error task | Always |
| D-pad ← / → | Navigate between milestones | Always |
| D-pad ↑ / ↓ | Navigate action sheet items (when sheet open) | Sheet open |
| D-pad ↑ / ↓ | Scroll focused card up/down (when sheet closed) | Sheet closed |
| Left stick ↑↓ | Fine scroll in focus zone | Always |
| L2 held | Enter diff-review overlay (stretch) | Always |
| L2 + touchpad | Step through file edit summaries (stretch) | Diff overlay |
| Right stick | Reserved | — |
| R2 | Reserved | — |
| Light bar | Focused task's status colour | Always |
| Haptic pulse | Background task changed status | Always |

**Light bar colours:**
- Queued = very dim (0.05, 0.05, 0.05)
- Running = blue (0, 0.4, 1)
- Blocked = orange (1, 0.4, 0)
- Done = green (0, 0.8, 0.2)
- Error = red (1, 0, 0)

## Cockpit UI layout

```
┌────────────────────────────────────────────────────────────┐
│ ● DualSense   Milestone 2/4: Dashboard UI   [▶2 !1]       │  ← header
├────────────────────────────────────────────────────────────┤
│                                                             │
│  [✓done] [▶running] [!blocked] [○queued] [○queued]       │  ← card strip
│                  ▲ focused                    touchpad →   │
│                                                             │
├────────────────────────────────────────────────────────────┤
│                                                             │
│  Task: Add card component    ▶ RUNNING                     │
│  ─────────────────────────────────────────────────────── │
│  "I've created CardView.swift and added it to the main     │  ← focus zone
│   layout. Now writing the animation for card selection..."  │
│                                                             │
│  ┌─────────────────────────────────────────────────────┐  │
│  │ ⚠ wants to run: swift build                        │  │
│  │           ✕ approve        ○ deny                  │  │
│  └─────────────────────────────────────────────────────┘  │
│                                                             │
└────────────────────────────────────────────────────────────┘
  △ action sheet    □ interrupt/dismiss    R1/L1 jump to pending
```

**Action sheet (△):**
```
  ┌─ Actions ──────────────────┐
  │  ▶ Add task to milestone   │
  │    Plan new milestone      │
  │    Mark milestone complete │
  │    Interrupt focused task  │
  │    Dismiss done card       │
  └────────────────────────────┘
  D-pad ↑↓ navigate    ✕ select    ○ dismiss
```

## Wire protocol

Backend → Swift on every state mutation:
```json
{ "type": "snapshot", "data": <ProjectState> }
```

Backend → Swift after AI milestone planning:
```json
{ "type": "milestone_plan", "milestone_id": "...", "tasks": [{ "title", "prompt", "effort" }] }
```

Swift → Backend:
```
approve / deny / interrupt / dismiss_done           (task_id)
enqueue_task                                        (milestone_id, title, prompt, effort, cwd)
dequeue_task / reorder_task                         (task_id, ...)
plan_milestone                                      (goal, cwd)  → AI decomposes → milestone_plan response
confirm_milestone                                   (milestone_id, tasks[])
complete_milestone / set_active_milestone           (milestone_id)
```

---

## Milestones

### ✅ Milestone 1 — SwiftUI + GCController input skeleton
- SwiftUI macOS app target (SPM, not Xcode)
- Detect DualSense connect/disconnect via `GCController` notifications
- Read all inputs (buttons, sticks, triggers, touchpad) via `GCDualSenseGamepad`
- Set light bar to a static test colour via `GCController.light`

### ✅ Milestone 2 — Orchestration backend skeleton
- TypeScript process using `@anthropic-ai/claude-agent-sdk`
- Minimal `query()` spawning one Claude Code session
- Stream events over local WebSocket as common `AgentEvent` JSON shape
- Stub approval callback

### ✅ Milestone 3 — Wire input to backend, backend state to output
- Touchpad/D-pad navigation drives card list fed by WebSocket
- ✕/○ calls into backend approval callback
- Light bar colour reflects focused card's status
- Haptic pulse on background agent status change

### ✅ Milestone 4 — Project Orchestrator + Cockpit UI
- **Backend:** `ProjectOrchestrator` class — Project→Milestone→Task hierarchy, per-task approval
  gates, auto-scheduler (3 concurrent max), `project-state.json` persistence; `planner.ts` for
  AI milestone decomposition via claude-haiku; full-snapshot wire protocol
- **Swift:** `ProjectState.swift` Codable model; Cockpit UI — `MilestoneHeaderView`,
  `CardStripView`, `FocusZoneView` (task detail + inline approval card), `ActionSheetView` (△),
  `MilestonePlanReviewView` (pilot reviews AI-generated task list before confirming)
- **Controller:** Full mapping refactor — ✕/○/△/□/L1/R1/D-pad all wired; `actionSheetBinding`
  closure pattern for ContentView↔ControllerManager coordination

### ✅ Milestone 4.5 — Voice input + scratch environment
- △ → "Plan new milestone" / "Add task" → mic overlay instead of keyboard
- `SFSpeechRecognizer` + `AVAudioEngine` for real-time transcription
- Light bar goes white while listening; touchpad click stops recording; ✕ confirms, ○ cancels
- ✕/○ contextually route to voice-confirm vs normal approve/deny
- `run.sh` wraps binary in `.app` bundle so macOS speech/mic permissions work
- Backend accepts target project dir as CLI arg (`npm run dev -- /path/to/project`)
- `~/Desktop/Development/ds5bridge-scratch` used as safe test sandbox

### Milestone 5 — Onboarding / initial planning session
- First launch (no `project-state.json`) triggers a guided planning session
- Pilot speaks a high-level project goal; haiku decomposes it into an initial milestone + task queue
- Pilot reviews and confirms before any agents start — no agents run until the pilot approves the plan
- Goal: make the first-run experience self-explanatory without any README or docs

### Milestone 6 — Project creation + navigation
- Voice-input a path or project name to create/open a project
- Backend accepts target dir as CLI arg today; UI flow replaces that
- List recent projects (stored alongside each `project-state.json`)
- D-pad or dedicated gesture to switch active project
- Each project gets its own `project-state.json` in its own cwd

### Milestone 6 — Polish + animations
- Milestone cross-fade on D-pad ←→ (`.transition(.opacity)`)
- Card strip spring scroll animation
- Status colour pulse on task state change
- Action sheet slide-in from bottom
- Approval card slide-in within focus zone
- Haptic pattern tuning (blocked = sharp pulse, done = soft double-tap)

### Milestone 7 — Diff review overlay (L2)
- Hold L2 → enter diff-review overlay on focused task
- Show per-file edit summaries
- L2 + touchpad swipe → step file by file
- ○ or release L2 → exit overlay

### Milestone 8 — Agent-agnostic expansion (stretch)
- Codex SDK adapter alongside Claude Agent SDK adapter
- Common `AgentAdapter` interface both implement
- Auth model for Codex (ChatGPT sign-in vs API key)

---

## Open questions

1. **Action sheet effort control** — D-pad ↑↓ adjusts effort level when sheet is open and "Add
   task" is selected. Effort applies per-task at enqueue time. Confirmed: not live mid-task.
2. **Touchpad click** — currently unassigned. Candidate: expand/collapse focus zone.
3. **Distribution** — aim for a draggable `.app` bundle, not "clone and build," once Milestone 5
   is done. Revisit packaging then.
4. **Multi-project** — current architecture is one `project-state.json` per backend process.
   Full project creation/navigation UI is Milestone 5. For now, pass target dir as CLI arg:
   `npm run dev -- /path/to/project`. Use `~/Desktop/Development/ds5bridge-scratch` for testing.

## Non-goals for v1

- Raw HID / hidapi / byte-offset report parsing (superseded by GCController)
- Adaptive trigger resistance effects (thin Apple API coverage, not needed for core loop)
- Windows/Linux support
- Kernel extensions or anything bypassing OS-intended behavior
