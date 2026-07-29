import Anthropic from "@anthropic-ai/sdk";
import { execSync } from "child_process";
import type { PlannedTask } from "./types.js";

const client = new Anthropic();

export async function planMilestone(goal: string, cwd: string): Promise<PlannedTask[]> {
  let fileTree = "";
  try {
    fileTree = execSync("find . -type f -not -path './.git/*' -not -path './node_modules/*' | head -50", {
      cwd, encoding: "utf8", timeout: 5000
    });
  } catch {}

  const response = await client.messages.create({
    model: "claude-haiku-4-5-20251001",
    max_tokens: 1024,
    system: `You are a software project planner. Break down a high-level goal into 3-6 concrete agent tasks.
Respond with ONLY valid JSON: an array of objects with keys "title" (string), "prompt" (string), "effort" ("low"|"medium"|"high"|"xhigh"|"max").
The prompt should be a complete, self-contained instruction for an AI coding agent.`,
    messages: [{
      role: "user",
      content: `Goal: ${goal}\n\nProject file tree:\n${fileTree}\n\nReturn JSON array of tasks.`
    }]
  });

  const text = response.content.find(b => b.type === "text")?.text ?? "[]";
  const jsonMatch = text.match(/\[[\s\S]*\]/);
  if (!jsonMatch) return [];

  try {
    return JSON.parse(jsonMatch[0]) as PlannedTask[];
  } catch {
    return [];
  }
}
