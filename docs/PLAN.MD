# DS5Bridge — Project Plan

## What this is

A DualSense (PS5 controller) command center for driving AI coding agents (Claude Code, and agent-agnostic where possible) on macOS. Physical controller as input (navigation, approvals, effort control), light bar + haptics as ambient status output, a native-feeling menu-style UI as the visual layer.

**Positioning:** OpenAI just shipped "Codex Micro," a $230 limited-run boutique keypad (Work Louder) with illuminated agent-status keys, a reasoning-effort dial, and a workflow joystick — tied specifically to Codex/ChatGPT desktop app. This project is the free, open-source, agent-agnostic answer: repurpose a controller most people already own instead of buying new hardware. Ship a tight, polished demo fast while this is a live news cycle.

## Important: scrap the earlier prototype's approach for INPUT reading

An earlier prototype in this repo used raw HID access (`hidapi` + manual byte-offset parsing of USB/Bluetooth reports) to read DualSense input, built on top of an even earlier raw IOKit USB-enumeration experiment. **Do not continue that approach for the app itself.** Reasons:
- Apple's `GameController` framework (`GCController`, specifically `GCDualSenseGamepad`) already exposes all DualSense inputs natively on macOS: buttons, D-pad, sticks, analog triggers, touchpad touches + click, connect/disconnect events — with zero manual HID report parsing.
- It also exposes **outputs**: light bar color via `GCController.light` (`GCDeviceLight`/`GCColor`), and haptics via `GCController.haptics` (a `CHHapticEngine`).
- This eliminates an entire layer of fragile, version-dependent byte-offset parsing (which also differs between USB and Bluetooth transports) for no loss of functionality needed here.
- The one gap: adaptive trigger *resistance* effects have thinner/newer Apple API coverage (`GCDualSenseAdaptiveTrigger`) — verify current method signatures against Apple's live developer docs before relying on this; it is not a blocker for v1 since v1 doesn't need adaptive trigger effects.

**Keep, for reference only, don't build further on:** the raw IOKit/hidapi exploration code and the `list_usb.c` IOKit USB-enumeration learning exercise. These were useful for understanding IOKit fundamentals (matching dictionaries, `io_service_t`, registry properties, `kIOUSBHostDeviceClassName` vs the legacy `kIOUSBDeviceClassName`) but are not part of the shipped app's architecture. Move them to a `/learning-notes/` or `/archive/` folder rather than deleting outright, since they document real gotchas (e.g. legacy vs modern USB class names) worth keeping around.

## Target architecture

```
DualSense (Bluetooth or USB-C)
      │  (GameController framework — native, no HID parsing)
      ▼
SwiftUI macOS app  ──────────────────────────────►  Light bar / haptics (GCController outputs)
      │
      │  drives menu navigation / selection state
      ▼
Orchestration backend (Python or TypeScript, using claude-agent-sdk
and optionally OpenAI's equivalent Codex SDK for agent-agnostic support)
      │
      │  query() / streaming events (tool calls, permission requests,
      │  completion, cost/usage) over local WebSocket + JSON
      ▼
Claude Code (or Codex) agent session(s)
      │
      ▼
Git repo(s) being worked on
```

Key architectural decisions locked in from prior discussion:
- **UI layer: SwiftUI**, not a browser/Electron/React web app. Rationale: avoids DOM/CSS animation limitations for a "satisfying game-menu" feel; native `GCController` support means zero HID plumbing for input; best OS integration. (Godot was considered as an alternative for richer built-in animation/juice tooling — not chosen for v1, but worth revisiting if SwiftUI's animation system can't hit the "satisfying" bar during Milestone 3 polish.)
- **Backend/orchestration: separate process**, using `claude-agent-sdk` (Python or TypeScript). This process owns spawning/managing agent sessions and streams structured state back to the SwiftUI app over a local WebSocket, JSON payloads (`nlohmann/json`-equivalent on the Swift/JS side is just `Codable`/`JSON.parse`).
- **Approvals are the key hook point**: the SDK supports a programmatic approval callback instead of blocking on a terminal keypress — this is exactly where the controller's ✕/○ buttons plug in.
- **Auth/cost model**: users authenticate with their own Claude subscription (not a bundled API key) — usage draws from their existing plan, not a separate metered cost the app owner has to absorb. Same applies if/when Codex support is added (ChatGPT sign-in vs API key — same distinction, same recommendation).
- **Agent-agnostic goal**: architect the orchestration layer with a thin adapter per backend (Claude Agent SDK adapter, optional Codex SDK adapter later), both translating into one common internal event shape (`agent_id`, `status: idle|running|blocked|done|error`, `last_message`, `pending_approval: {description, risk_level}|null`). The SwiftUI app and controller-mapping layer only ever see this common shape, never SDK-specific types.

## Controller mapping (workflow-agnostic — designed to match 2026 agent-orchestration patterns: solo, parallel workers, pipeline, hub-and-spoke, swarm; kanban/tiled-pane style dashboards)

| Input | Action |
|---|---|
| Touchpad swipe | Navigate between agent cards |
| Touchpad click | Select/focus an agent |
| ✕ (Cross) | Approve / confirm (permission prompt, accept diff) |
| ○ (Circle) | Deny / reject / back out |
| Triangle | Spawn new agent (opens task-select submenu) |
| Square | Pause / interrupt focused agent |
| R2 (analog) | Reasoning/effort level for the focused or about-to-spawn agent — **open design question, decide before building:** does this apply per-spawn (set effort before committing) or live mid-task (adjust a running agent)? Pick one for v1; note the other as a stretch goal. |
| L2 (analog) | Scrub through a diff; held + touchpad = step file-by-file |
| R1 / L1 | Next / previous unresolved item across the whole fleet (pending question or approval) |
| D-pad | Switch orchestration/view mode (solo / parallel / pipeline view) — only needed if v1 supports more than one view; otherwise defer |
| Light bar | Focused agent's status color (idle/running/blocked/done/error) |
| Haptic pulse | A background (non-focused) agent needs attention |

## Milestones

**Milestone 1 — SwiftUI + GCController input skeleton**
- SwiftUI macOS app target
- Detect DualSense connect/disconnect via `GCController.controllers()` / notifications
- Read and print all inputs (buttons, sticks, triggers, touchpad) to prove `GCDualSenseGamepad` access works — this replaces the old hidapi print-loop milestone
- Set light bar to a static test color via `GCController.light` to prove output access works

**Milestone 2 — Orchestration backend skeleton**
- Python or TypeScript process using `claude-agent-sdk`
- Minimal `query()` call spawning one Claude Code session on a test repo
- Stream its events out over a local WebSocket as the common JSON event shape defined above
- Stub `approval_callback` wired to two placeholder functions (to be connected to ✕/○ later)

**Milestone 3 — Wire input to backend, backend state to output**
- SwiftUI touchpad/D-pad navigation drives a basic card list (even placeholder cards) fed by the WebSocket stream
- ✕/○ calls into the backend's approval callback
- Light bar color reflects focused card's status stream
- Haptic pulse fires on a background-agent status change

**Milestone 4 — Polish pass**
- Menu animation/transition quality ("satisfying" bar) — revisit Godot only if SwiftUI can't hit this
- Spawn-new-agent submenu (Triangle)
- Diff scrubbing (L2 + touchpad)
- R2 reasoning-effort control, per the design decision above

**Milestone 5 — Agent-agnostic expansion (stretch)**
- Codex SDK adapter alongside the Claude Agent SDK adapter
- Confirm auth model (ChatGPT sign-in vs API key) mirrors the Claude side's subscription-usage approach

## Open questions to resolve before/during build (flag to the person, don't silently assume)

1. R2 effort control: per-spawn vs live mid-task (Milestone 4 blocker)
2. Whether v1 needs multiple orchestration "views" (D-pad mode switch) or a single flat card list is enough to start
3. Exact DualSense product ID(s) to hardcode/verify if any legacy HID fallback is ever needed (unlikely given the GCController approach, but keep in mind if Apple's framework ever lacks a needed input)
4. Distribution/setup friction: aim for a built app the person can drag into Applications, not "clone and build from source," if wider attention is the goal — revisit packaging approach once Milestone 4 is done

## Non-goals for v1 (explicitly out of scope, don't build unless asked)

- Bluetooth-specific raw HID handling (superseded by GCController; N/A regardless of transport)
- Kernel extensions / jailbreaking / anything bypassing Sony's or the OS's intended behavior
- Full adaptive-trigger resistance effects (thin Apple API support, not needed for core loop)
- Windows/Linux support