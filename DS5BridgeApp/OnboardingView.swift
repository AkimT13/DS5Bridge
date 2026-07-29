import SwiftUI

struct OnboardingView: View {
    @ObservedObject var voice: VoiceInputManager
    var isPlanning: Bool = false
    let onGoalSpoken: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // Title
            VStack(spacing: 6) {
                Text("DS5Bridge")
                    .font(.system(.title2, design: .monospaced).bold())
                Text("DualSense controller for Claude Code agents")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer().frame(height: 32)

            Divider()

            Spacer().frame(height: 24)

            // Instruction
            VStack(spacing: 16) {
                if isPlanning {
                    VStack(spacing: 8) {
                        ProgressView()
                            .scaleEffect(0.8)
                        Text("Planning your milestone…")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                switch voice.state {
                case .idle, .requesting:
                    VStack(spacing: 8) {
                        Text("Speak your project goal to get started.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("△  to begin")
                            .font(.system(.caption, design: .monospaced).bold())
                            .foregroundStyle(.primary)
                        Text("e.g. \"build a REST API with user authentication\"")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .italic()
                    }

                case .listening:
                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(.red)
                                .frame(width: 7, height: 7)
                                .opacity(blinkOpacity)
                                .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: blinkOpacity)
                                .onAppear { blinkOpacity = 0.2 }
                            Text("Listening…")
                                .font(.caption.bold())
                                .foregroundStyle(.red)
                        }
                        if !voice.liveTranscript.isEmpty {
                            Text(voice.liveTranscript)
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }
                        Text("△  to stop")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                case .transcribed(let text):
                    VStack(spacing: 10) {
                        Text(text)
                            .font(.caption)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        HStack(spacing: 20) {
                            Text("△ or ✕  Confirm")
                                .font(.caption2.bold())
                                .foregroundStyle(.green)
                            Text("○  Re-record")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }

                case .error(let msg):
                    Text(msg)
                        .font(.caption2)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                } // end isPlanning else
            }
            .frame(minHeight: 80)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @State private var blinkOpacity: Double = 1.0
}
