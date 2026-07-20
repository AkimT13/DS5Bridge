import Foundation

enum AgentStatus: String, Codable, Equatable {
    case idle, running, blocked, done, error
}

struct PendingApproval: Codable, Equatable {
    let description: String
    let risk_level: String  // "low" | "high"
}

struct AgentCard: Codable, Identifiable, Equatable {
    let agent_id: String
    let status: AgentStatus
    let last_message: String?
    let pending_approval: PendingApproval?

    var id: String { agent_id }
}
