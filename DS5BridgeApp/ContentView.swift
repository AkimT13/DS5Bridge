import SwiftUI

struct ContentView: View {
    @StateObject private var controller = ControllerManager()
    @StateObject private var backend = BackendSession()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {

            // ── Header ──────────────────────────────────────────────────
            HStack(spacing: 8) {
                Circle()
                    .fill(controller.isConnected ? Color.cyan : Color.gray.opacity(0.35))
                    .frame(width: 9, height: 9)
                Text(controller.status)
                    .font(.system(.caption, design: .monospaced))
                Spacer()
                Text("ws://localhost:8765")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)

            Divider()

            // ── Agent cards ──────────────────────────────────────────────
            if backend.agents.isEmpty {
                Text("Waiting for backend…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 100, alignment: .center)
            } else {
                CardListView(agents: backend.agents, focusedIndex: backend.focusedIndex)
                    .frame(height: 190)
            }

            Divider()

            // ── Input log ────────────────────────────────────────────────
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 1) {
                        ForEach(Array(controller.inputLog.enumerated()), id: \.offset) { idx, line in
                            Text(line)
                                .font(.system(.caption2, design: .monospaced))
                                .id(idx)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 4)
                }
                .frame(minHeight: 100)
                .onChange(of: controller.inputLog.count) { count in
                    if count > 0 {
                        withAnimation { proxy.scrollTo(count - 1, anchor: .bottom) }
                    }
                }
            }
        }
        .onAppear {
            controller.backend = backend
        }
        // Light bar tracks focused card's status
        .onChange(of: backend.focusedAgent?.status) { status in
            if let status { controller.setLightBar(for: status) }
        }
        // Haptic pulse when a background agent changes status
        .onChange(of: backend.backgroundChangeCount) { _ in
            controller.hapticPulse()
        }
    }
}
