import { WebSocketServer, WebSocket } from "ws";
import { runAgent, setBroadcastHook } from "./agent.js";
import { approve, deny } from "./approval.js";
import type { AgentEvent, ClientMessage } from "./types.js";

const PORT = 8765;
const wss = new WebSocketServer({ port: PORT });

const clients = new Set<WebSocket>();

function broadcast(event: AgentEvent): void {
  const payload = JSON.stringify(event);
  for (const client of clients) {
    if (client.readyState === WebSocket.OPEN) {
      client.send(payload);
    }
  }
}

// Inject broadcast so the agent can push events (e.g. blocked state) mid-run.
setBroadcastHook(broadcast);

wss.on("connection", (ws) => {
  clients.add(ws);
  console.log(`[ws] client connected (${clients.size} total)`);

  ws.on("message", (raw) => {
    let msg: ClientMessage;
    try {
      msg = JSON.parse(raw.toString()) as ClientMessage;
    } catch {
      console.warn("[ws] bad JSON from client");
      return;
    }

    if (msg.type === "approve") {
      approve();
    } else if (msg.type === "deny") {
      deny();
    } else if (msg.type === "spawn") {
      startSession(msg.prompt, msg.cwd);
    }
  });

  ws.on("close", () => {
    clients.delete(ws);
    console.log(`[ws] client disconnected (${clients.size} total)`);
  });
});

console.log(`[ds5bridge] backend listening on ws://localhost:${PORT}`);

// ---------------------------------------------------------------------------
// Minimal demo: spawn one agent on startup so there is something to observe.
// In Milestone 3 this moves to an explicit "spawn" message from the Swift app.
// ---------------------------------------------------------------------------
const DEMO_PROMPT = "List the files in the current directory and summarize what the project does in one sentence.";
const DEMO_CWD = process.cwd();

async function startSession(prompt: string, cwd: string): Promise<void> {
  const agent_id = `agent-${Date.now()}`;
  console.log(`[agent] starting ${agent_id} in ${cwd}`);

  for await (const event of runAgent(agent_id, prompt, cwd)) {
    console.log(`[agent] ${event.status}: ${event.last_message ?? event.pending_approval?.description ?? ""}`);
    broadcast(event);
  }
}

// Small delay so any connecting client catches the first event.
setTimeout(() => startSession(DEMO_PROMPT, DEMO_CWD), 500);
