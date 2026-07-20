// The single JSON shape the Swift app ever sees over the WebSocket.
// Both sides of the wire must mirror this — TypeScript enforces the producer side,
// Swift's Codable enforces the consumer side.

export type AgentStatus = "idle" | "running" | "blocked" | "done" | "error";

export interface PendingApproval {
  description: string;
  risk_level: "low" | "high";
}

export interface AgentEvent {
  agent_id: string;
  status: AgentStatus;
  last_message: string | null;
  pending_approval: PendingApproval | null;
}

// Messages the Swift app (or any client) can send to the backend.
export type ClientMessage =
  | { type: "approve" }
  | { type: "deny" }
  | { type: "spawn"; prompt: string; cwd: string };
