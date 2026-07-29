import SwiftUI

struct FocusZoneView: View {
    let task: AgentTask?
    let onApprove: () -> Void
    let onDeny: () -> Void

    @State private var glowPulse = false

    var body: some View {
        Group {
            if let task {
                VStack(alignment: .leading, spacing: 8) {
                    // Task header
                    HStack {
                        Circle()
                            .fill(task.status.color)
                            .frame(width: 8, height: 8)
                        Text(task.title)
                            .font(.system(.caption, design: .monospaced).bold())
                        Spacer()
                        Text(task.status.label)
                            .font(.caption2.bold())
                            .foregroundStyle(task.status.color)
                    }

                    Divider()

                    // Last message
                    ScrollView {
                        Text(task.last_message ?? "Waiting…")
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(task.last_message != nil ? .primary : .tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    // Approval card
                    if let approval = task.pending_approval {
                        Divider()
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 4) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.orange)
                                    .font(.caption2)
                                Text("Approval needed")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.orange)
                                Spacer()
                                Text(approval.risk_level.uppercased())
                                    .font(.caption2)
                                    .foregroundStyle(approval.risk_level == "high" ? .red : .orange)
                            }
                            Text(approval.description)
                                .font(.caption2)
                                .lineLimit(3)
                                .foregroundStyle(.secondary)
                            HStack(spacing: 16) {
                                Button("✕  Approve", action: onApprove)
                                    .font(.caption2)
                                    .foregroundStyle(.green)
                                    .buttonStyle(.plain)
                                Button("○  Deny", action: onDeny)
                                    .font(.caption2)
                                    .foregroundStyle(.red)
                                    .buttonStyle(.plain)
                            }
                        }
                        .padding(8)
                        .background(Color.orange.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .shadow(color: .orange.opacity(glowPulse ? 0.6 : 0.15), radius: glowPulse ? 10 : 4)
                        .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: glowPulse)
                        .onAppear { glowPulse = true }
                        .onDisappear { glowPulse = false }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .padding()
            } else {
                Text("No task selected")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
    }
}
