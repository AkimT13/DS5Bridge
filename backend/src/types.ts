export type TaskStatus = "queued" | "running" | "blocked" | "done" | "error";
export type MilestoneStatus = "queued" | "in_progress" | "complete";
export type EffortLevel = "low" | "medium" | "high" | "xhigh" | "max";

export interface PendingApproval {
  description: string;
  risk_level: "low" | "high";
}

export interface Task {
  task_id: string;
  milestone_id: string;
  title: string;
  prompt: string;
  cwd: string;
  effort: EffortLevel;
  status: TaskStatus;
  queue_position: number;
  last_message: string | null;
  pending_approval: PendingApproval | null;
  session_id?: string;
  created_at: number;
  started_at?: number;
  completed_at?: number;
}

export interface Milestone {
  milestone_id: string;
  title: string;
  description: string;
  status: MilestoneStatus;
  tasks: Task[];
  created_at: number;
  completed_at?: number;
}

export interface Project {
  name: string;
  cwd: string;
  created_at: number;
}

export interface ProjectState {
  project: Project;
  milestones: Milestone[];
  active_milestone_id: string;
  max_concurrent: number;
  updated_at: number;
}

export interface PlannedTask {
  title: string;
  prompt: string;
  effort: EffortLevel;
}

export type ClientMessage =
  | { type: "approve"; task_id: string }
  | { type: "deny"; task_id: string }
  | { type: "interrupt"; task_id: string }
  | { type: "dismiss_done"; task_id: string }
  | { type: "enqueue_task"; milestone_id: string; title: string; prompt: string; effort: EffortLevel; cwd: string }
  | { type: "dequeue_task"; task_id: string }
  | { type: "reorder_task"; task_id: string; new_position: number }
  | { type: "plan_milestone"; goal: string; cwd: string }
  | { type: "confirm_milestone"; milestone_id: string; tasks: PlannedTask[] }
  | { type: "complete_milestone"; milestone_id: string }
  | { type: "set_active_milestone"; milestone_id: string };

export interface ServerMessage {
  type: "snapshot";
  data: ProjectState;
}
