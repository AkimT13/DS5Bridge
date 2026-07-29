import SwiftUI

struct MilestonePlanReviewView: View {
    let milestoneId: String
    var tasks: [PlannedTask]
    let onConfirm: ([PlannedTask]) -> Void
    let onCancel: () -> Void

    @State private var selectedIndex = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Proposed Tasks")
                    .font(.caption.bold())
                Spacer()
                Button("Cancel", action: onCancel)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 6)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(tasks.enumerated()), id: \.element.id) { idx, task in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(task.title)
                                    .font(.caption.bold())
                                Spacer()
                                Text(task.effort.rawValue)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Text(task.prompt)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        .padding(8)
                        .background(idx == selectedIndex ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .onTapGesture { selectedIndex = idx }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
            .frame(maxHeight: 200)

            Divider()

            HStack {
                Text("\(tasks.count) tasks")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("✕  Confirm & Start") {
                    onConfirm(tasks)
                }
                .font(.caption2.bold())
                .foregroundStyle(.green)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.2), lineWidth: 1))
        .frame(width: 320)
    }
}
