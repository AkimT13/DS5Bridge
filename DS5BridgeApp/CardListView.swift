import SwiftUI

// MARK: - AgentStatus UI helpers

extension AgentStatus {
    var color: Color {
        switch self {
        case .idle:    return .secondary
        case .running: return .blue
        case .blocked: return .orange
        case .done:    return .green
        case .error:   return .red
        }
    }

    var label: String { rawValue.uppercased() }
}

// MARK: - Card list

struct CardListView: View {
    let agents: [AgentCard]
    let focusedIndex: Int

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Array(agents.enumerated()), id: \.element.id) { idx, card in
                        AgentCardView(card: card, isFocused: idx == focusedIndex)
                            .id(idx)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .onChange(of: focusedIndex) { idx in
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo(idx, anchor: .center)
                }
            }
        }
    }
}

// MARK: - Single card

struct AgentCardView: View {
    let card: AgentCard
    let isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Status row
            HStack(spacing: 5) {
                Circle()
                    .fill(card.status.color)
                    .frame(width: 7, height: 7)
                Text(card.status.label)
                    .font(.caption2.bold())
                    .foregroundStyle(card.status.color)
                Spacer(minLength: 0)
            }

            // Agent ID
            Text(card.agent_id)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Divider()

            // Last message
            if let msg = card.last_message {
                Text(msg)
                    .font(.caption)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("—")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            // Approval prompt
            if let approval = card.pending_approval {
                Divider()
                Text(approval.description)
                    .font(.caption2)
                    .italic()
                    .lineLimit(2)
                    .foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    Label("✕  approve", systemImage: "")
                        .font(.caption2)
                        .foregroundStyle(.green)
                    Label("○  deny", systemImage: "")
                        .font(.caption2)
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(10)
        .frame(width: 210, alignment: .topLeading)
        .background(
            isFocused
                ? Color.accentColor.opacity(0.12)
                : Color.secondary.opacity(0.07)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isFocused ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
    }
}
