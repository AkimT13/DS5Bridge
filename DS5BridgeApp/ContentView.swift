import SwiftUI

struct ContentView: View {
    @StateObject private var controller = ControllerManager()
    @StateObject private var backend = BackendSession()
    @StateObject private var voice = VoiceInputManager()
    @State private var actionSheetOpen = false
    @State private var actionSheetSelectedIndex = 0
    @State private var planReviewSelectedIndex = 0
    @State private var isPlanning = false
    @State private var voicePurpose: VoiceInputPurpose? = nil
    @State private var hudFeedback: ControllerManager.ButtonFeedback? = nil
    @State private var hudVisible = false

    var body: some View {
        ZStack(alignment: .bottom) {
            if backend.isOnboarding && backend.pendingMilestone == nil {
                // ── Onboarding ─────────────────────────────────────────────
                OnboardingView(voice: voice, isPlanning: isPlanning, onGoalSpoken: { text in
                    guard let state = backend.state else { return }
                    isPlanning = true
                    backend.sendPlanMilestone(goal: text, cwd: state.project.cwd)
                })
            } else {
                // ── Cockpit ─────────────────────────────────────────────────
                VStack(alignment: .leading, spacing: 0) {
                    MilestoneHeaderView(backend: backend, isConnected: controller.isConnected, controllerStatus: controller.status)
                    Divider()

                    if let ms = backend.activeMilestone, !ms.tasks.isEmpty {
                        CardStripView(tasks: ms.tasks, focusedIndex: backend.focusedTaskIndex)
                            .frame(height: 180)
                    } else {
                        Text("No tasks in this milestone")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 180, alignment: .center)
                    }

                    Divider()

                    FocusZoneView(
                        task: backend.focusedTask,
                        onApprove: { backend.sendApprove() },
                        onDeny: { backend.sendDeny() }
                    )
                    .frame(minHeight: 120)
                }
            }

            // ── Overlays (shown over both onboarding and cockpit) ──────────
            if actionSheetOpen {
                ActionSheetView(
                    isPresented: $actionSheetOpen,
                    selectedIndex: $actionSheetSelectedIndex,
                    milestone: backend.activeMilestone,
                    focusedTask: backend.focusedTask,
                    onAction: handleAction
                )
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if isPlanning {
                PlanningIndicatorView()
                    .padding(.bottom, 12)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if let pending = backend.pendingMilestone {
                MilestonePlanReviewView(
                    milestoneId: pending.milestone_id,
                    tasks: pending.tasks,
                    selectedIndex: $planReviewSelectedIndex,
                    onConfirm: { tasks in
                        backend.sendConfirmMilestone(milestoneId: pending.milestone_id, tasks: tasks)
                        backend.pendingMilestone = nil
                        voice.reset()
                    },
                    onCancel: {
                        backend.pendingMilestone = nil
                        voice.reset()
                    }
                )
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if let purpose = voicePurpose {
                VoiceInputOverlay(
                    purpose: purpose,
                    voice: voice,
                    onConfirm: { text in
                        voicePurpose = nil
                        handleVoiceConfirm(text: text, purpose: purpose)
                    },
                    onCancel: { voicePurpose = nil }
                )
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if hudVisible, let fb = hudFeedback {
                ButtonHUDView(feedback: fb)
                    .padding(.trailing, 12)
                    .padding(.bottom, 12)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .transition(.opacity.combined(with: .scale(scale: 0.85, anchor: .bottomTrailing)))
            }
        }
        .onAppear {
            controller.backend = backend
            controller.actionSheetBinding = { actionSheetOpen = $0 }
            controller.voiceStopBinding = { voice.stopListening() }
            updateControllerBindings()
        }
        .onChange(of: actionSheetOpen) { open in
            controller.actionSheetIsOpen = open
            if open {
                actionSheetSelectedIndex = 0
                let items = ActionSheetItem.allCases
                controller.actionSheetNavigateBinding = { delta in
                    actionSheetSelectedIndex = max(0, min(items.count - 1, actionSheetSelectedIndex + delta))
                }
                controller.actionSheetSelectBinding = {
                    let item = items[actionSheetSelectedIndex]
                    actionSheetOpen = false
                    handleAction(item)
                }
            } else {
                controller.actionSheetSelectBinding = nil
                controller.actionSheetNavigateBinding = nil
            }
        }
        .onChange(of: backend.focusedTask?.status) { status in
            if let status { controller.setLightBar(for: status) }
        }
        .onChange(of: backend.backgroundChangeCount) { _ in
            controller.hapticPulse()
        }
        .onChange(of: voicePurpose != nil) { isOpen in
            updateControllerBindings()
            if isOpen {
                controller.setListeningLightBar()
            } else if let status = backend.focusedTask?.status {
                controller.setLightBar(for: status)
            }
        }
        .onChange(of: backend.pendingMilestone != nil) { hasPlan in
            isPlanning = false
            planReviewSelectedIndex = 0
            if hasPlan {
                let tasks = backend.pendingMilestone?.tasks ?? []
                controller.voiceConfirmBinding = {
                    guard let pending = backend.pendingMilestone else { return }
                    backend.sendConfirmMilestone(milestoneId: pending.milestone_id, tasks: tasks)
                    backend.pendingMilestone = nil
                    voice.reset()
                }
                controller.voiceCancelBinding = {
                    backend.pendingMilestone = nil
                    voice.reset()
                }
                controller.actionSheetNavigateBinding = { delta in
                    planReviewSelectedIndex = max(0, min(tasks.count - 1, planReviewSelectedIndex + delta))
                }
            } else {
                controller.voiceConfirmBinding = nil
                controller.voiceCancelBinding = nil
                controller.actionSheetNavigateBinding = nil
                updateControllerBindings()
            }
        }
        .onChange(of: backend.state?.milestones.first?.tasks.count) { _ in
            updateControllerBindings()
            if backend.isOnboarding { controller.setListeningLightBar() }
        }
        .onChange(of: controller.lastFeedback?.id) { _ in
            guard let fb = controller.lastFeedback else { return }
            hudFeedback = fb
            withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) { hudVisible = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                withAnimation(.easeOut(duration: 0.25)) { hudVisible = false }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: actionSheetOpen)
        .animation(.easeInOut(duration: 0.2), value: backend.pendingMilestone != nil)
        .animation(.easeInOut(duration: 0.2), value: voicePurpose != nil)
        .animation(.easeInOut(duration: 0.3), value: backend.isOnboarding)
    }

    // MARK: - Controller binding management

    private func updateControllerBindings() {
        if voicePurpose != nil {
            // Voice overlay active — ✕ confirms, ○ cancels
            controller.voiceConfirmBinding = {
                if case .transcribed(let text) = voice.state, let purpose = voicePurpose {
                    voicePurpose = nil
                    handleVoiceConfirm(text: text, purpose: purpose)
                }
            }
            controller.voiceCancelBinding = { voicePurpose = nil }
        } else if backend.isOnboarding {
            // Onboarding — △ starts voice, ✕ confirms goal, ○ re-records
            // △ advances through the whole flow: idle→listen, listening→stop, transcribed→confirm
            controller.onboardingTriangleBinding = {
                switch voice.state {
                case .idle, .error:
                    voice.startListening()
                    controller.setListeningLightBar()
                case .listening:
                    voice.stopListening()
                case .transcribed(let text):
                    guard let state = backend.state else { return }
                    voice.reset()
                    backend.sendPlanMilestone(goal: text, cwd: state.project.cwd)
                case .requesting:
                    break
                }
            }
            controller.voiceConfirmBinding = {
                if case .transcribed(let text) = voice.state {
                    guard let state = backend.state else { return }
                    voice.reset()
                    backend.sendPlanMilestone(goal: text, cwd: state.project.cwd)
                }
            }
            controller.voiceCancelBinding = {
                voice.reset()
            }
        } else {
            // Normal cockpit — clear all voice/onboarding bindings
            controller.voiceConfirmBinding = nil
            controller.voiceCancelBinding = nil
            controller.onboardingTriangleBinding = nil
        }
    }

    // MARK: - Action handlers

    private func handleAction(_ item: ActionSheetItem) {
        switch item {
        case .addTask:       voicePurpose = .addTask
        case .planMilestone: voicePurpose = .planMilestone
        case .markComplete:
            if let ms = backend.activeMilestone { backend.sendCompleteMilestone(ms.milestone_id) }
        case .interrupt:     backend.sendInterrupt()
        case .dismiss:       backend.sendDismiss()
        }
    }

    private func handleVoiceConfirm(text: String, purpose: VoiceInputPurpose) {
        guard let state = backend.state else { return }
        switch purpose {
        case .planMilestone:
            isPlanning = true
            backend.sendPlanMilestone(goal: text, cwd: state.project.cwd)
        case .addTask:
            guard let ms = backend.activeMilestone else { return }
            backend.sendEnqueueTask(
                milestoneId: ms.milestone_id,
                title: String(text.prefix(40)),
                prompt: text,
                effort: .medium,
                cwd: state.project.cwd
            )
        }
    }
}

// MARK: - Milestone header

struct MilestoneHeaderView: View {
    @ObservedObject var backend: BackendSession
    let isConnected: Bool
    let controllerStatus: String

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isConnected ? Color.cyan : Color.gray.opacity(0.35))
                .frame(width: 9, height: 9)

            if let ms = backend.activeMilestone, let state = backend.state {
                let idx = (state.milestones.firstIndex { $0.milestone_id == ms.milestone_id } ?? 0) + 1
                let total = state.milestones.count
                Text("Milestone \(idx)/\(total): \(ms.title)")
                    .font(.system(.caption, design: .monospaced))
                Spacer()
                milestoneHealth(ms: ms)
            } else {
                Text(controllerStatus)
                    .font(.system(.caption, design: .monospaced))
                Spacer()
                Text("ws://localhost:8765")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func milestoneHealth(ms: Milestone) -> some View {
        let running = ms.tasks.filter { $0.status == .running }.count
        let blocked = ms.tasks.filter { $0.status == .blocked }.count
        let errors  = ms.tasks.filter { $0.status == .error  }.count

        HStack(spacing: 6) {
            if running > 0 { Label("\(running)", systemImage: "play.fill").font(.caption2).foregroundStyle(.blue) }
            if blocked > 0 { Label("\(blocked)", systemImage: "exclamationmark.triangle.fill").font(.caption2).foregroundStyle(.orange) }
            if errors  > 0 { Label("\(errors)",  systemImage: "xmark.circle.fill").font(.caption2).foregroundStyle(.red) }
        }
    }
}
