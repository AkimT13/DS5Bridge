import SwiftUI

struct ButtonHUDView: View {
    let feedback: ControllerManager.ButtonFeedback

    var color: Color {
        switch feedback.colorName {
        case "green":  return .green
        case "red":    return .red
        case "orange": return .orange
        case "blue":   return .blue
        default:       return .primary
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(feedback.symbol)
                .font(.system(.caption, design: .monospaced).bold())
                .foregroundStyle(color)
            Text(feedback.action)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.regularMaterial)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(color.opacity(0.4), lineWidth: 1))
    }
}
