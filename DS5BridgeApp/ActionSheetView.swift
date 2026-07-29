import SwiftUI

enum ActionSheetItem: String, CaseIterable {
    case addTask = "Add task to milestone"
    case planMilestone = "Plan new milestone"
    case markComplete = "Mark milestone complete"
    case interrupt = "Interrupt focused task"
    case dismiss = "Dismiss done card"
}

struct ActionSheetView: View {
    @Binding var isPresented: Bool
    let milestone: Milestone?
    let focusedTask: AgentTask?
    let onAction: (ActionSheetItem) -> Void

    @State private var selectedIndex = 0

    var items: [ActionSheetItem] { ActionSheetItem.allCases }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Actions")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 6)

            Divider()

            ForEach(Array(items.enumerated()), id: \.element) { idx, item in
                Button {
                    onAction(item)
                    isPresented = false
                } label: {
                    HStack {
                        Text(item.rawValue)
                            .font(.caption)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(idx == selectedIndex ? Color.accentColor.opacity(0.15) : Color.clear)
                }
                .buttonStyle(.plain)
            }

            Divider()

            Text("D-pad ↑↓ navigate  ✕ select  ○ dismiss")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.2), lineWidth: 1))
        .frame(width: 260)
    }
}
