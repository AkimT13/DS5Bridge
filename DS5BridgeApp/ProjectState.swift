import Foundation

enum TaskStatus: String, Codable { case queued, running, blocked, done, error }
enum MilestoneStatus: String, Codable { case queued, in_progress, complete }
enum EffortLevel: String, Codable { case low, medium, high, xhigh, max }

struct PendingApproval: Codable, Equatable {
    var description: String
    var risk_level: String
}

struct AgentTask: Codable, Identifiable, Equatable {
    var task_id: String
    var milestone_id: String
    var title: String
    var prompt: String
    var cwd: String
    var effort: EffortLevel
    var status: TaskStatus
    var queue_position: Int
    var last_message: String?
    var pending_approval: PendingApproval?
    var created_at: Double
    var started_at: Double?
    var completed_at: Double?

    var id: String { task_id }
}

struct Milestone: Codable, Identifiable, Equatable {
    var milestone_id: String
    var title: String
    var description: String
    var status: MilestoneStatus
    var tasks: [AgentTask]
    var created_at: Double
    var completed_at: Double?

    var id: String { milestone_id }
}

struct Project: Codable, Equatable {
    var name: String
    var cwd: String
    var created_at: Double
}

struct ProjectState: Codable, Equatable {
    var project: Project
    var milestones: [Milestone]
    var active_milestone_id: String
    var max_concurrent: Int
    var updated_at: Double
}

struct PlannedTask: Codable, Identifiable {
    var title: String
    var prompt: String
    var effort: EffortLevel
    var id: String { title }
}

// Incoming server envelope
struct ServerSnapshot: Codable {
    var type: String
    var data: ProjectState?
    var milestone_id: String?
    var tasks: [PlannedTask]?
}

// No UI extensions here — they live in CardStripView.swift
