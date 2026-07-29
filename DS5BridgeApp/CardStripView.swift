import SwiftUI

// MARK: - TaskStatus UI helpers

extension TaskStatus {
    var color: Color {
        switch self {
        case .queued:  return .secondary
        case .running: return .blue
        case .blocked: return .orange
        case .done:    return .green
        case .error:   return .red
        }
    }

    var label: String { rawValue.uppercased() }

    var lightBarColor: (r: Float, g: Float, b: Float) {
        switch self {
        case .queued:  return (0.05, 0.05, 0.05)
        case .running: return (0.0, 0.4, 1.0)
        case .blocked: return (1.0, 0.4, 0.0)
        case .done:    return (0.0, 0.8, 0.2)
        case .error:   return (1.0, 0.0, 0.0)
        }
    }
}

// MARK: - Card strip

struct CardStripView: View {
    let tasks: [AgentTask]
    let focusedIndex: Int

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Array(tasks.enumerated()), id: \.element.id) { idx, task in
                        TaskCardView(task: task, isFocused: idx == focusedIndex)
                            .id(idx)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .onChange(of: focusedIndex) { idx in
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    proxy.scrollTo(idx, anchor: .center)
                }
            }
        }
    }
}

// MARK: - Single task card

struct TaskCardView: View {
    let task: AgentTask
    let isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Status row
            HStack(spacing: 5) {
                Circle()
                    .fill(task.status.color)
                    .frame(width: 7, height: 7)
                    .animation(.easeInOut(duration: 0.3), value: task.status)
                Text(task.status.label)
                    .font(.caption2.bold())
                    .foregroundStyle(task.status.color)
                    .animation(.easeInOut(duration: 0.3), value: task.status)
                Spacer(minLength: 0)
                Text(task.effort.rawValue)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Text(task.title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Divider()

            if let msg = task.last_message {
                Text(msg)
                    .font(.caption)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("—")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            if let approval = task.pending_approval {
                Divider()
                Text(approval.description)
                    .font(.caption2)
                    .italic()
                    .lineLimit(2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(width: 200, alignment: .topLeading)
        .background(
            isFocused
                ? Color.accentColor.opacity(0.12)
                : Color.secondary.opacity(0.07)
        )
        .animation(.easeInOut(duration: 0.3), value: task.status)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isFocused ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: isFocused)
    }
}
