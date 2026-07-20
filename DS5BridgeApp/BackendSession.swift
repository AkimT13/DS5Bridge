import Foundation

class BackendSession: ObservableObject {
    @Published var agents: [AgentCard] = []
    @Published var focusedIndex: Int = 0
    @Published var backgroundChangeCount: Int = 0

    var focusedAgent: AgentCard? {
        agents.indices.contains(focusedIndex) ? agents[focusedIndex] : nil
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
        guard
            let data = json.data(using: .utf8),
            let card = try? JSONDecoder().decode(AgentCard.self, from: data)
        else { return }

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            if let idx = self.agents.firstIndex(where: { $0.agent_id == card.agent_id }) {
                let isFocused = idx == self.focusedIndex
                self.agents[idx] = card
                if !isFocused { self.backgroundChangeCount += 1 }
            } else {
                self.agents.append(card)
            }
        }
    }

    // MARK: - Navigation (touchpad / D-pad → Milestone 3)

    func navigate(delta: Int) {
        guard !agents.isEmpty else { return }
        focusedIndex = max(0, min(agents.count - 1, focusedIndex + delta))
    }

    // MARK: - Outbound messages to backend

    func sendApprove() { send(#"{"type":"approve"}"#) }
    func sendDeny()    { send(#"{"type":"deny"}"#) }

    func sendSpawn(prompt: String, cwd: String) {
        let payload: [String: String] = ["type": "spawn", "prompt": prompt, "cwd": cwd]
        if let data = try? JSONEncoder().encode(payload),
           let json = String(data: data, encoding: .utf8) { send(json) }
    }

    private func send(_ json: String) {
        task?.send(.string(json)) { err in
            if let err { print("[ws] send error: \(err)") }
        }
    }
}
