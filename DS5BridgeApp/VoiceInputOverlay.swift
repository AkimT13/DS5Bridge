import SwiftUI

enum VoiceInputPurpose {
    case planMilestone
    case addTask
}

struct VoiceInputOverlay: View {
    let purpose: VoiceInputPurpose
    @ObservedObject var voice: VoiceInputManager
    let onConfirm: (String) -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: stateIcon)
                    .foregroundStyle(stateColor)
                    .opacity(voice.state == .listening ? 1.0 : 0.7)
                    .animation(
                        voice.state == .listening
                            ? Animation.easeInOut(duration: 0.6).repeatForever(autoreverses: true)
                            : .default,
                        value: voice.state == .listening
                    )
                Text(headerText)
                    .font(.caption.bold())
                Spacer()
                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            Divider()

            // Transcript area
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.secondary.opacity(0.08))
                    .frame(minHeight: 60)

                if voice.liveTranscript.isEmpty {
                    Text(placeholderText)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .padding(8)
                } else {
                    Text(voice.liveTranscript)
                        .font(.caption)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            // Status / hint
            switch voice.state {
            case .listening:
                HStack(spacing: 6) {
                    Circle()
                        .fill(.red)
                        .frame(width: 6, height: 6)
                    Text("Listening… touchpad click to stop")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            case .transcribed(let text):
                if !text.isEmpty {
                    HStack(spacing: 12) {
                        Button("✕  Confirm") { onConfirm(text) }
                            .font(.caption2.bold())
                            .foregroundStyle(.green)
                            .buttonStyle(.plain)
                        Button("○  Re-record") {
                            voice.reset()
                            voice.startListening()
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .buttonStyle(.plain)
                    }
                }
            case .error(let msg):
                Text(msg)
                    .font(.caption2)
                    .foregroundStyle(.red)
            case .requesting:
                Text("Requesting permissions…")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            case .idle:
                EmptyView()
            }
        }
        .padding(12)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.2), lineWidth: 1))
        .frame(width: 320)
        .onAppear { voice.startListening() }
        .onDisappear { voice.reset() }
    }

    private var stateIcon: String {
        switch voice.state {
        case .listening: return "mic.fill"
        case .transcribed: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        default: return "mic"
        }
    }

    private var stateColor: Color {
        switch voice.state {
        case .listening: return .red
        case .transcribed: return .green
        case .error: return .orange
        default: return .secondary
        }
    }

    private var headerText: String {
        switch purpose {
        case .planMilestone: return "Speak your milestone goal"
        case .addTask: return "Speak your task description"
        }
    }

    private var placeholderText: String {
        switch purpose {
        case .planMilestone: return "e.g. \"add user authentication with email and password\""
        case .addTask: return "e.g. \"write unit tests for the login controller\""
        }
    }
}
