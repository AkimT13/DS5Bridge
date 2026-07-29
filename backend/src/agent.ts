import { query } from "@anthropic-ai/claude-agent-sdk";
import type { SDKMessage, SDKAssistantMessage, SDKResultSuccess } from "@anthropic-ai/claude-agent-sdk";
import type { Task } from "./types.js";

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

export async function runAgentTask(
  task: Task,
  abort: AbortController,
  onApprovalNeeded: (resolve: (approved: boolean) => void) => void,
  onUpdate: (patch: Partial<Task>) => void
): Promise<void> {
  onUpdate({ status: "running", last_message: "Starting…" });

  try {
    const session = query({
      prompt: task.prompt,
      options: {
        cwd: task.cwd,
        permissionMode: "default",
        canUseTool: async (toolName, input, { description, title }) => {
          const label = description ?? title ?? `${toolName}: ${JSON.stringify(input).slice(0, 80)}`;

          onUpdate({
            status: "blocked",
            pending_approval: {
              description: label,
              risk_level: isHighRisk(toolName) ? "high" : "low",
            },
          });

          const approved = await new Promise<boolean>((resolve) => {
            onApprovalNeeded(resolve);
          });

          return approved
            ? { behavior: "allow" as const }
            : { behavior: "deny" as const, message: "Denied by user." };
        },
      },
    });

    for await (const msg of session as AsyncIterable<SDKMessage>) {
      if (abort.signal.aborted) break;

      if (msg.type === "assistant") {
        const text = extractText(msg as SDKAssistantMessage);
        if (text) onUpdate({ last_message: text });
      } else if (msg.type === "result") {
        const r = msg as SDKResultSuccess;
        const cost = r.total_cost_usd?.toFixed(4) ?? "?";
        onUpdate({
          status: "done",
          last_message: r.result ? r.result.slice(0, 200) : `Done. Cost: $${cost}`,
          pending_approval: null,
          completed_at: Date.now(),
        });
      }
    }
  } catch (err) {
    if (!abort.signal.aborted) {
      onUpdate({
        status: "error",
        last_message: err instanceof Error ? err.message : String(err),
      });
    }
  }
}
