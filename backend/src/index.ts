import { WebSocketServer, WebSocket } from "ws";
import { ProjectOrchestrator } from "./orchestrator.js";
import { planMilestone } from "./planner.js";
import { runAgentTask } from "./agent.js";
import type { ClientMessage, ProjectState, Task } from "./types.js";

const PORT = 8765;
// Target project directory. Pass as first CLI arg for now:
//   npm run dev -- /path/to/project
// Full project creation/navigation UI is a future milestone.
const CWD = process.argv[2] ?? process.cwd();

const clients = new Set<WebSocket>();

function broadcast(state: ProjectState): void {
  const payload = JSON.stringify({ type: "snapshot", data: state });
  for (const client of clients) {
    if (client.readyState === WebSocket.OPEN) {
      client.send(payload);
    }
  }
}

const orchestrator = new ProjectOrchestrator(
  CWD,
  broadcast,
  async (task: Task, abort: AbortController, onApprovalNeeded) => {
    await runAgentTask(task, abort, onApprovalNeeded, (patch) => {
      orchestrator.updateTask(task.task_id, patch);
    });
  }
);

const wss = new WebSocketServer({ port: PORT });

wss.on("connection", (ws) => {
  clients.add(ws);
  console.log(`[ws] client connected (${clients.size} total)`);

  // Send current state immediately on connect
  ws.send(JSON.stringify({ type: "snapshot", data: orchestrator.getState() }));

  ws.on("message", async (raw) => {
    let msg: ClientMessage;
    try {
      msg = JSON.parse(raw.toString()) as ClientMessage;
    } catch {
      console.warn("[ws] bad JSON from client");
      return;
    }

    switch (msg.type) {
      case "approve":        orchestrator.approve(msg.task_id); break;
      case "deny":           orchestrator.deny(msg.task_id); break;
      case "interrupt":      orchestrator.interruptTask(msg.task_id); break;
      case "dismiss_done":   orchestrator.dismissDone(msg.task_id); break;
      case "enqueue_task":   orchestrator.enqueueTask(msg); break;
      case "dequeue_task":   orchestrator.dequeueTask(msg.task_id); break;
      case "reorder_task":   orchestrator.reorderTask(msg.task_id, msg.new_position); break;
      case "complete_milestone": orchestrator.completeMilestone(msg.milestone_id); break;
      case "set_active_milestone": orchestrator.setActiveMilestone(msg.milestone_id); break;
      case "plan_milestone": {
        const tasks = await planMilestone(msg.goal, msg.cwd);
        const ms = orchestrator.addMilestone(msg.goal, msg.goal);
        ws.send(JSON.stringify({ type: "snapshot", data: orchestrator.getState() }));
        // Also send a special planned milestone response
        ws.send(JSON.stringify({
          type: "milestone_plan",
          milestone_id: ms.milestone_id,
          tasks
        }));
        break;
      }
      case "confirm_milestone":
        orchestrator.confirmMilestone(msg.milestone_id, msg.tasks, CWD);
        break;
    }
  });

  ws.on("close", () => {
    clients.delete(ws);
    console.log(`[ws] client disconnected (${clients.size} total)`);
  });
});

console.log(`[ds5bridge] backend listening on ws://localhost:${PORT}`);

// Kick off scheduling for any tasks that were queued before restart
orchestrator.tick();
