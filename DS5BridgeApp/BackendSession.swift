import Foundation

class BackendSession: ObservableObject {
    @Published var state: ProjectState?
    @Published var activeMilestoneIndex: Int = 0
    @Published var focusedTaskIndex: Int = 0
    @Published var backgroundChangeCount: Int = 0
    @Published var pendingMilestone: (milestone_id: String, tasks: [PlannedTask])?

    var isOnboarding: Bool {
        guard let state else { return false }
        return state.milestones.count == 1
            && state.milestones[0].title == "Initial"
            && state.milestones[0].tasks.isEmpty
    }

    var activeMilestone: Milestone? {
        guard let state else { return nil }
        return state.milestones.first { $0.milestone_id == state.active_milestone_id }
    }

    var focusedTask: AgentTask? {
        guard let ms = activeMilestone, ms.tasks.indices.contains(focusedTaskIndex) else { return nil }
        return ms.tasks[focusedTaskIndex]
    }

    private var task: URLSessionWebSocketTask?
    private let url = URL(string: "ws://localhost:8765")!

    init() { connect() }

    // MARK: - Connection

    private func connect() {
        task?.cancel()
        task = URLSession.shared.webSocketTask(with: url)
        task?.resume()
        receive()
    }

    private func receive() {
        task?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let msg):
                if case .string(let text) = msg { self.handle(text) }
                self.receive()
            case .failure:
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.connect() }
            }
        }
    }

    private func handle(_ json: String) {
        guard let data = json.data(using: .utf8),
              let snap = try? JSONDecoder().decode(ServerSnapshot.self, from: data)
        else { return }

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            if snap.type == "snapshot", let newState = snap.data {
                let oldState = self.state
                self.state = newState

                // Clamp focused index
                let taskCount = self.activeMilestone?.tasks.count ?? 0
                if self.focusedTaskIndex >= taskCount { self.focusedTaskIndex = max(0, taskCount - 1) }

                // Update activeMilestoneIndex to match state
                if let idx = newState.milestones.firstIndex(where: { $0.milestone_id == newState.active_milestone_id }) {
                    self.activeMilestoneIndex = idx
                }

                // Count background changes for haptic
                if let old = oldState, let activeMsId = self.activeMilestone?.milestone_id {
                    let oldFocused = old.milestones.first { $0.milestone_id == activeMsId }?.tasks[safe: self.focusedTaskIndex]
                    let newActive = self.activeMilestone
                    for (i, task) in (newActive?.tasks ?? []).enumerated() {
                        if i != self.focusedTaskIndex {
                            let oldTask = oldFocused?.task_id == task.task_id ? oldFocused : old.milestones.first { $0.milestone_id == activeMsId }?.tasks.first { $0.task_id == task.task_id }
                            if oldTask?.status != task.status {
                                self.backgroundChangeCount += 1
                            }
                        }
                    }
                }
            } else if snap.type == "milestone_plan", let mid = snap.milestone_id, let tasks = snap.tasks {
                self.pendingMilestone = (milestone_id: mid, tasks: tasks)
            }
        }
    }

    // MARK: - Navigation

    func navigateTask(delta: Int) {
        let count = activeMilestone?.tasks.count ?? 0
        guard count > 0 else { return }
        focusedTaskIndex = max(0, min(count - 1, focusedTaskIndex + delta))
    }

    func navigateMilestone(delta: Int) {
        guard let state else { return }
        let newIdx = max(0, min(state.milestones.count - 1, activeMilestoneIndex + delta))
        if newIdx != activeMilestoneIndex {
            let ms = state.milestones[newIdx]
            sendSetActiveMilestone(ms.milestone_id)
        }
    }

    func jumpToNextPending() {
        guard let tasks = activeMilestone?.tasks else { return }
        let count = tasks.count
        for offset in 1...count {
            let idx = (focusedTaskIndex + offset) % count
            if tasks[idx].status == .blocked || tasks[idx].status == .error {
                focusedTaskIndex = idx; return
            }
        }
    }

    func jumpToPrevPending() {
        guard let tasks = activeMilestone?.tasks else { return }
        let count = tasks.count
        for offset in 1...count {
            let idx = (focusedTaskIndex - offset + count) % count
            if tasks[idx].status == .blocked || tasks[idx].status == .error {
                focusedTaskIndex = idx; return
            }
        }
    }

    // MARK: - Outbound

    func sendApprove()   { if let id = focusedTask?.task_id { send(#"{"type":"approve","task_id":"\#(id)"}"#) } }
    func sendDeny()      { if let id = focusedTask?.task_id { send(#"{"type":"deny","task_id":"\#(id)"}"#) } }
    func sendInterrupt() { if let id = focusedTask?.task_id { send(#"{"type":"interrupt","task_id":"\#(id)"}"#) } }
    func sendDismiss()   { if let id = focusedTask?.task_id { send(#"{"type":"dismiss_done","task_id":"\#(id)"}"#) } }

    func sendEnqueueTask(milestoneId: String, title: String, prompt: String, effort: EffortLevel, cwd: String) {
        let payload: [String: String] = [
            "type": "enqueue_task",
            "milestone_id": milestoneId,
            "title": title,
            "prompt": prompt,
            "effort": effort.rawValue,
            "cwd": cwd
        ]
        if let data = try? JSONEncoder().encode(payload), let json = String(data: data, encoding: .utf8) { send(json) }
    }

    func sendPlanMilestone(goal: String, cwd: String) {
        let payload: [String: String] = ["type": "plan_milestone", "goal": goal, "cwd": cwd]
        if let data = try? JSONEncoder().encode(payload), let json = String(data: data, encoding: .utf8) { send(json) }
    }

    func sendConfirmMilestone(milestoneId: String, tasks: [PlannedTask]) {
        struct Confirm: Encodable {
            var type: String
            var milestone_id: String
            var tasks: [PlannedTask]
        }
        let msg = Confirm(type: "confirm_milestone", milestone_id: milestoneId, tasks: tasks)
        if let data = try? JSONEncoder().encode(msg), let json = String(data: data, encoding: .utf8) { send(json) }
    }

    func sendCompleteMilestone(_ milestoneId: String) {
        send(#"{"type":"complete_milestone","milestone_id":"\#(milestoneId)"}"#)
    }

    func sendSetActiveMilestone(_ milestoneId: String) {
        send(#"{"type":"set_active_milestone","milestone_id":"\#(milestoneId)"}"#)
    }

    private func send(_ json: String) {
        task?.send(.string(json)) { err in
            if let err { print("[ws] send error: \(err)") }
        }
    }
}

// MARK: - Array safe subscript

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
