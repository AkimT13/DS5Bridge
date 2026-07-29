import { query } from "@anthropic-ai/claude-agent-sdk";
import type { SDKMessage, SDKAssistantMessage, SDKResultSuccess } from "@anthropic-ai/claude-agent-sdk";
import { execSync } from "child_process";
import type { PlannedTask } from "./types.js";

export async function planMilestone(goal: string, cwd: string): Promise<PlannedTask[]> {
  let fileTree = "";
  try {
    fileTree = execSync(
      "find . -type f -not -path './.git/*' -not -path './node_modules/*' | head -50",
      { cwd, encoding: "utf8", timeout: 5000 }
    );
  } catch {}

  const prompt = `You are a software project planner. Break this goal into 3-6 concrete coding agent tasks.

Goal: ${goal}

Project file tree:
${fileTree || "(empty directory)"}

Respond with ONLY a raw JSON array — no markdown fences, no explanation. Each object must have:
- "title": short task name (string)
- "prompt": complete self-contained instruction for an AI coding agent (string)
- "effort": one of "low", "medium", "high", "xhigh", "max" (string)

Example output:
[{"title":"Set up database schema","prompt":"Create a PostgreSQL schema file at db/schema.sql with tables for users and sessions...","effort":"medium"}]`;

  let fullText = "";

  const session = query({
    prompt,
    options: {
      cwd,
      permissionMode: "bypassPermissions",
    },
  });

  for await (const msg of session as AsyncIterable<SDKMessage>) {
    if (msg.type === "assistant") {
      const blocks = (msg as SDKAssistantMessage).message.content;
      fullText += blocks
        .filter((b): b is Extract<typeof b, { type: "text" }> => b.type === "text")
        .map((b) => b.text)
        .join("");
    } else if (msg.type === "result") {
      const result = (msg as SDKResultSuccess).result;
      if (result) fullText = result;
    }
  }

  const jsonMatch = fullText.match(/\[[\s\S]*?\]/);
  if (!jsonMatch) return [];

  try {
    return JSON.parse(jsonMatch[0]) as PlannedTask[];
  } catch {
    return [];
  }
}
