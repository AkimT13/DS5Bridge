import { query } from "@anthropic-ai/claude-agent-sdk";
import type { SDKMessage, SDKAssistantMessage, SDKResultSuccess } from "@anthropic-ai/claude-agent-sdk";
import type { AgentEvent } from "./types.js";
import { waitForApproval } from "./approval.js";

function makeEvent(
  agent_id: string,
  partial: Partial<AgentEvent>
): AgentEvent {
  return {
    agent_id,
    status: "running",
    last_message: null,
    pending_approval: null,
    ...partial,
  };
}

function extractText(msg: SDKAssistantMessage): string | null {
  const blocks = msg.message.content;
  const text = blocks
    .filter((b): b is Extract<typeof b, { type: "text" }> => b.type === "text")
    .map((b) => b.text)
    .join("")
    .trim();
  return text || null;
}

function isHighRisk(toolName: string): boolean {
  return ["Bash", "Write", "Edit", "NotebookEdit"].includes(toolName);
}

export async function* runAgent(
  agent_id: string,
  prompt: string,
  cwd: string
): AsyncGenerator<AgentEvent> {
  yield makeEvent(agent_id, { status: "running", last_message: "Starting…" });

  try {
    const session = query({
      prompt,
      options: {
        cwd,
        permissionMode: "default",
        canUseTool: async (toolName, input, { description, title }) => {
          const label =
            description ?? title ?? `${toolName}: ${JSON.stringify(input).slice(0, 80)}`;

          // Signal to all listeners that approval is needed
          pendingBroadcast?.({
            agent_id,
            status: "blocked",
            last_message: null,
            pending_approval: {
              description: label,
              risk_level: isHighRisk(toolName) ? "high" : "low",
            },
          });

          const approved = await waitForApproval();

          // Clear blocked state once resolved
          pendingBroadcast?.(
            makeEvent(agent_id, { status: "running", last_message: null })
          );

          return approved
            ? { behavior: "allow" as const }
            : { behavior: "deny" as const, message: "Denied by user." };
        },
      },
    });

    for await (const msg of session as AsyncIterable<SDKMessage>) {
      if (msg.type === "assistant") {
        const text = extractText(msg);
        if (text) {
          yield makeEvent(agent_id, { last_message: text });
        }
      } else if (msg.type === "result") {
        const r = msg as SDKResultSuccess;
        const cost = r.total_cost_usd?.toFixed(4) ?? "?";
        yield makeEvent(agent_id, {
          status: "done",
          last_message: r.result ? r.result.slice(0, 200) : `Done. Cost: $${cost}`,
        });
      }
    }
  } catch (err) {
    yield makeEvent(agent_id, {
      status: "error",
      last_message: err instanceof Error ? err.message : String(err),
    });
  }
}

// Broadcast hook injected by the server so the agent can push blocked events
// without circular imports.
let pendingBroadcast: ((event: AgentEvent) => void) | null = null;

export function setBroadcastHook(fn: (event: AgentEvent) => void): void {
  pendingBroadcast = fn;
}
