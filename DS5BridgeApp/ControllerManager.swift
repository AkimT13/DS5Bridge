import Foundation
import GameController
import CoreHaptics

class ControllerManager: ObservableObject {
    struct ButtonFeedback: Equatable {
        let symbol: String
        let action: String
        let colorName: String
        let id: UUID
        init(_ symbol: String, _ action: String, _ colorName: String) {
            self.symbol = symbol; self.action = action
            self.colorName = colorName; self.id = UUID()
        }
    }

    @Published var status = "No controller detected"
    @Published var isConnected = false
    @Published var lastFeedback: ButtonFeedback? = nil

    weak var backend: BackendSession?
    var actionSheetBinding: ((Bool) -> Void)?
    var actionSheetIsOpen = false
    var actionSheetSelectBinding: (() -> Void)?
    var actionSheetNavigateBinding: ((Int) -> Void)?
    var voiceStopBinding: (() -> Void)?
    var voiceConfirmBinding: (() -> Void)?
    var voiceCancelBinding: (() -> Void)?
    var onboardingTriangleBinding: (() -> Void)?

    private var attached: GCController?
    private var hapticEngine: CHHapticEngine?

    private var touchpadNavigated = false
    private var dpadLastX: Float = 0
    private var dpadYActive = false

    init() {
        NotificationCenter.default.addObserver(self, selector: #selector(didConnect(_:)), name: .GCControllerDidConnect, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(didDisconnect(_:)), name: .GCControllerDidDisconnect, object: nil)
        for c in GCController.controllers() where c.extendedGamepad != nil { attach(c); break }
    }

    // MARK: - GCController notifications

    @objc private func didConnect(_ n: Notification) {
        guard let c = n.object as? GCController, c.extendedGamepad != nil, attached == nil else { return }
        attach(c)
    }

    @objc private func didDisconnect(_ n: Notification) {
        guard (n.object as? GCController) === attached else { return }
        attached = nil; hapticEngine = nil
        main { [weak self] in self?.status = "Controller disconnected"; self?.isConnected = false }
    }

    private func attach(_ c: GCController) {
        attached = c
        let name = c.vendorName ?? "Controller"
        main { [weak self] in self?.status = "Connected: \(name)"; self?.isConnected = true }
        c.light?.color = GCColor(red: 0.0, green: 0.4, blue: 1.0)
        if let haptics = c.haptics?.createEngine(withLocality: .default) {
            try? haptics.start()
            hapticEngine = haptics
        }
        guard let gp = c.extendedGamepad else { return }
        wireHandlers(gp)
    }

    // MARK: - Input handlers

    private func wireHandlers(_ gp: GCExtendedGamepad) {
        gp.buttonA.pressedChangedHandler      = { [weak self] _, _, p in if p { self?.approve() } }
        gp.buttonB.pressedChangedHandler      = { [weak self] _, _, p in if p { self?.deny() } }
        gp.buttonY.pressedChangedHandler      = { [weak self] _, _, p in if p { self?.toggleActionSheet() } }
        gp.buttonX.pressedChangedHandler      = { [weak self] _, _, p in if p { self?.interruptOrDismiss() } }
        gp.rightShoulder.pressedChangedHandler = { [weak self] _, _, p in if p { self?.jumpToNextPending() } }
        gp.leftShoulder.pressedChangedHandler  = { [weak self] _, _, p in if p { self?.jumpToPrevPending() } }
        gp.leftTrigger.valueChangedHandler    = { _, _, _ in }
        gp.rightTrigger.valueChangedHandler   = { _, _, _ in }
        gp.leftThumbstick.valueChangedHandler  = { _, _, _ in }
        gp.rightThumbstick.valueChangedHandler = { _, _, _ in }
        gp.leftThumbstickButton?.pressedChangedHandler  = { _, _, _ in }
        gp.rightThumbstickButton?.pressedChangedHandler = { _, _, _ in }
        gp.buttonMenu.pressedChangedHandler    = { _, _, _ in }
        gp.buttonOptions?.pressedChangedHandler = { _, _, _ in }

        gp.dpad.valueChangedHandler = { [weak self] _, x, y in self?.dpad(x: x, y: y) }

        if let ds = gp as? GCDualSenseGamepad {
            ds.touchpadButton.pressedChangedHandler = { [weak self] _, _, p in
                if p { self?.voiceStopBinding?() }
            }
            ds.touchpadPrimary.valueChangedHandler = { [weak self] _, x, y in
                guard let self else { return }
                if abs(x) < 0.1 { self.touchpadNavigated = false }
                else if !self.touchpadNavigated {
                    if x > 0.55 { main { self.backend?.navigateTask(delta: +1) }; self.touchpadNavigated = true }
                    else if x < -0.55 { main { self.backend?.navigateTask(delta: -1) }; self.touchpadNavigated = true }
                }
            }
            ds.touchpadSecondary.valueChangedHandler = { _, _, _ in }
        }
    }

    // MARK: - Actions

    private func fb(_ symbol: String, _ action: String, _ color: String) {
        main { self.lastFeedback = ButtonFeedback(symbol, action, color) }
    }

    private func approve() {
        main {
            if let confirm = self.voiceConfirmBinding { confirm(); self.fb("✕", "Confirm", "green") }
            else if let select = self.actionSheetSelectBinding { select(); self.fb("✕", "Select", "blue") }
            else { self.backend?.sendApprove(); self.fb("✕", "Approve", "green") }
        }
    }

    private func deny() {
        main {
            if let cancel = self.voiceCancelBinding { cancel(); self.fb("○", "Cancel", "red") }
            else if self.actionSheetIsOpen { self.actionSheetBinding?(false); self.fb("○", "Dismiss", "red") }
            else { self.backend?.sendDeny(); self.fb("○", "Deny", "red") }
        }
    }

    private func toggleActionSheet() {
        main {
            if let onboarding = self.onboardingTriangleBinding {
                onboarding()
                self.fb("△", "Listen", "white")
            } else {
                self.actionSheetBinding?(!self.actionSheetIsOpen)
                self.fb("△", self.actionSheetIsOpen ? "Close" : "Actions", "white")
            }
        }
    }

    private func interruptOrDismiss() {
        main { [weak self] in
            guard let self, let task = self.backend?.focusedTask else { return }
            if task.status == .done { self.backend?.sendDismiss(); self.fb("□", "Dismiss", "orange") }
            else if task.status == .running || task.status == .blocked { self.backend?.sendInterrupt(); self.fb("□", "Interrupt", "orange") }
        }
    }

    private func jumpToNextPending() { main { self.backend?.jumpToNextPending(); self.fb("R1", "Next pending", "orange") } }
    private func jumpToPrevPending() { main { self.backend?.jumpToPrevPending(); self.fb("L1", "Prev pending", "orange") } }

    private func dpad(x: Float, y: Float) {
        // Milestone navigation (left/right) — suppressed when sheet is open
        if !actionSheetIsOpen {
            if x > 0.5 && dpadLastX <= 0.5  { main { self.backend?.navigateMilestone(delta: +1) } }
            if x < -0.5 && dpadLastX >= -0.5 { main { self.backend?.navigateMilestone(delta: -1) } }
        }
        dpadLastX = x

        // Up/down: navigate sheet items or task list
        if abs(y) > 0.5 && !dpadYActive {
            if let navigate = actionSheetNavigateBinding { main { navigate(y > 0 ? -1 : +1) } }
            else { main { self.backend?.navigateTask(delta: y > 0 ? -1 : +1) } }
            dpadYActive = true
        }
        if abs(y) < 0.1 { dpadYActive = false }
    }

    // MARK: - Outputs

    func setLightBar(for status: TaskStatus) {
        let c = status.lightBarColor
        attached?.light?.color = GCColor(red: c.r, green: c.g, blue: c.b)
    }

    func setListeningLightBar() {
        attached?.light?.color = GCColor(red: 1.0, green: 1.0, blue: 1.0)
    }

    func hapticPulse() {
        guard let engine = hapticEngine else { return }
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.6),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5),
            ],
            relativeTime: 0
        )
        guard let pattern = try? CHHapticPattern(events: [event], parameters: []),
              let player = try? engine.makePlayer(with: pattern) else { return }
        try? player.start(atTime: CHHapticTimeImmediate)
    }
}

// MARK: - Helpers

private func main(_ block: @escaping () -> Void) {
    if Thread.isMainThread { block() } else { DispatchQueue.main.async(execute: block) }
}
