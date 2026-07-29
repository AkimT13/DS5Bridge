import { randomUUID } from "crypto";
import { readFileSync, writeFileSync, existsSync } from "fs";
import { join } from "path";
import type { ProjectState, Milestone, Task, PlannedTask, EffortLevel, TaskStatus } from "./types.js";

interface RunningSession {
  task: Task;
  approvalGate: ((approved: boolean) => void) | null;
  abort: AbortController;
}

export class ProjectOrchestrator {
  private state: ProjectState;
  private running = new Map<string, RunningSession>();
  private statePath: string;
  private broadcast: (state: ProjectState) => void;
  private spawnAgent: (task: Task, abort: AbortController, onApproval: (resolve: (approved: boolean) => void) => void) => Promise<void>;

  constructor(
    cwd: string,
    broadcast: (state: ProjectState) => void,
    spawnAgent: (task: Task, abort: AbortController, onApproval: (resolve: (approved: boolean) => void) => void) => Promise<void>
  ) {
    this.broadcast = broadcast;
    this.spawnAgent = spawnAgent;
    this.statePath = join(cwd, "project-state.json");

    if (existsSync(this.statePath)) {
      try {
        this.state = JSON.parse(readFileSync(this.statePath, "utf8")) as ProjectState;
        // Reset running tasks to queued on restart
        for (const ms of this.state.milestones) {
          for (const task of ms.tasks) {
            if (task.status === "running" || task.status === "blocked") {
              task.status = "queued";
              task.started_at = undefined;
              task.pending_approval = null;
            }
          }
        }
        console.log("[orchestrator] loaded project-state.json");
      } catch {
        this.state = this.fresh(cwd);
      }
    } else {
      this.state = this.fresh(cwd);
    }
  }

  private fresh(cwd: string): ProjectState {
    const ms: Milestone = {
      milestone_id: randomUUID(),
      title: "Initial",
      description: "First milestone",
      status: "in_progress",
      tasks: [],
      created_at: Date.now(),
    };
    return {
      project: { name: cwd.split("/").pop() ?? "project", cwd, created_at: Date.now() },
      milestones: [ms],
      active_milestone_id: ms.milestone_id,
      max_concurrent: 3,
      updated_at: Date.now(),
    };
  }

  getState(): ProjectState { return this.state; }

  // ── Scheduling ──────────────────────────────────────────────────────────────

  tick(): void {
    if (this.running.size >= this.state.max_concurrent) return;
    const activeMilestone = this.state.milestones.find(m => m.milestone_id === this.state.active_milestone_id);
    if (!activeMilestone) return;

    const queued = activeMilestone.tasks
      .filter(t => t.status === "queued")
      .sort((a, b) => a.queue_position - b.queue_position);

    for (const task of queued) {
      if (this.running.size >= this.state.max_concurrent) break;
      this.spawn(task);
    }
  }

  private spawn(task: Task): void {
    const abort = new AbortController();
    const session: RunningSession = { task, approvalGate: null, abort };
    this.running.set(task.task_id, session);

    this.updateTask(task.task_id, { status: "running", started_at: Date.now() });

    this.spawnAgent(
      task,
      abort,
      (resolve) => {
        const s = this.running.get(task.task_id);
        if (s) s.approvalGate = resolve;
      }
    ).then(() => {
      this.running.delete(task.task_id);
      this.tick();
    }).catch(() => {
      this.running.delete(task.task_id);
      this.tick();
    });
  }

  // ── Task operations ─────────────────────────────────────────────────────────

  enqueueTask(params: { milestone_id: string; title: string; prompt: string; effort: EffortLevel; cwd: string }): Task {
    const ms = this.state.milestones.find(m => m.milestone_id === params.milestone_id);
    if (!ms) throw new Error(`Milestone ${params.milestone_id} not found`);

    const maxPos = ms.tasks.reduce((m, t) => Math.max(m, t.queue_position), -1);
    const task: Task = {
      task_id: randomUUID(),
      milestone_id: params.milestone_id,
      title: params.title,
      prompt: params.prompt,
      cwd: params.cwd,
      effort: params.effort,
      status: "queued",
      queue_position: maxPos + 1,
      last_message: null,
      pending_approval: null,
      created_at: Date.now(),
    };
    ms.tasks.push(task);
    this.save();
    this.emit();
    this.tick();
    return task;
  }

  dequeueTask(task_id: string): void {
    for (const ms of this.state.milestones) {
      const idx = ms.tasks.findIndex(t => t.task_id === task_id);
      if (idx !== -1) {
        const [task] = ms.tasks.splice(idx, 1);
        if (task.status === "running" || task.status === "blocked") {
          this.running.get(task_id)?.abort.abort();
          this.running.delete(task_id);
        }
        this.save(); this.emit();
        return;
      }
    }
  }

  reorderTask(task_id: string, new_position: number): void {
    for (const ms of this.state.milestones) {
      const task = ms.tasks.find(t => t.task_id === task_id);
      if (task) {
        task.queue_position = new_position;
        this.save(); this.emit();
        return;
      }
    }
  }

  interruptTask(task_id: string): void {
    const session = this.running.get(task_id);
    if (session) {
      session.abort.abort();
      this.running.delete(task_id);
      this.updateTask(task_id, { status: "error", last_message: "Interrupted by user", completed_at: Date.now() });
      this.tick();
    }
  }

  dismissDone(task_id: string): void {
    for (const ms of this.state.milestones) {
      const idx = ms.tasks.findIndex(t => t.task_id === task_id && t.status === "done");
      if (idx !== -1) { ms.tasks.splice(idx, 1); this.save(); this.emit(); return; }
    }
  }

  // ── Approvals ───────────────────────────────────────────────────────────────

  approve(task_id: string): void {
    const session = this.running.get(task_id);
    if (session?.approvalGate) {
      const gate = session.approvalGate;
      session.approvalGate = null;
      this.updateTask(task_id, { status: "running", pending_approval: null });
      gate(true);
    }
  }

  deny(task_id: string): void {
    const session = this.running.get(task_id);
    if (session?.approvalGate) {
      const gate = session.approvalGate;
      session.approvalGate = null;
      this.updateTask(task_id, { status: "running", pending_approval: null });
      gate(false);
    }
  }

  // ── Milestone management ────────────────────────────────────────────────────

  addMilestone(title: string, description: string): Milestone {
    const ms: Milestone = {
      milestone_id: randomUUID(),
      title,
      description,
      status: "queued",
      tasks: [],
      created_at: Date.now(),
    };
    this.state.milestones.push(ms);
    this.save(); this.emit();
    return ms;
  }

  confirmMilestone(milestone_id: string, tasks: PlannedTask[], cwd: string): void {
    const ms = this.state.milestones.find(m => m.milestone_id === milestone_id);
    if (!ms) return;

    tasks.forEach((t, i) => {
      ms.tasks.push({
        task_id: randomUUID(),
        milestone_id,
        title: t.title,
        prompt: t.prompt,
        cwd,
        effort: t.effort,
        status: "queued",
        queue_position: i,
        last_message: null,
        pending_approval: null,
        created_at: Date.now(),
      });
    });

    ms.status = "in_progress";
    this.state.active_milestone_id = milestone_id;
    this.save(); this.emit();
    this.tick();
  }

  completeMilestone(milestone_id: string): void {
    const ms = this.state.milestones.find(m => m.milestone_id === milestone_id);
    if (!ms) return;
    ms.status = "complete";
    ms.completed_at = Date.now();
    this.save(); this.emit();
  }

  setActiveMilestone(milestone_id: string): void {
    if (this.state.milestones.some(m => m.milestone_id === milestone_id)) {
      this.state.active_milestone_id = milestone_id;
      this.save(); this.emit();
    }
  }

  // ── Task update helper ──────────────────────────────────────────────────────

  updateTask(task_id: string, patch: Partial<Task>): void {
    for (const ms of this.state.milestones) {
      const task = ms.tasks.find(t => t.task_id === task_id);
      if (task) {
        Object.assign(task, patch);
        this.save(); this.emit();
        return;
      }
    }
  }

  // ── Persistence ─────────────────────────────────────────────────────────────

  private save(): void {
    this.state.updated_at = Date.now();
    try { writeFileSync(this.statePath, JSON.stringify(this.state, null, 2)); } catch {}
  }

  private emit(): void {
    this.broadcast(this.state);
  }
}
