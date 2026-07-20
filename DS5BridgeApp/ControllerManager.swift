import Foundation
import GameController
import CoreHaptics

class ControllerManager: ObservableObject {
    @Published var status = "No controller detected"
    @Published var isConnected = false
    @Published var inputLog: [String] = []

    // Injected by ContentView after both objects are created.
    weak var backend: BackendSession?

    private var attached: GCController?
    private var hapticEngine: CHHapticEngine?

    // Swipe-tracking state
    private var touchpadNavigated = false
    private var dpadLastX: Float = 0

    init() {
        NotificationCenter.default.addObserver(
            self, selector: #selector(didConnect(_:)),
            name: .GCControllerDidConnect, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(didDisconnect(_:)),
            name: .GCControllerDidDisconnect, object: nil)

        for c in GCController.controllers() where c.extendedGamepad != nil {
            attach(c); break
        }
    }

    // MARK: - GCController notifications

    @objc private func didConnect(_ n: Notification) {
        guard let c = n.object as? GCController, c.extendedGamepad != nil, attached == nil else { return }
        attach(c)
    }

    @objc private func didDisconnect(_ n: Notification) {
        guard (n.object as? GCController) === attached else { return }
        attached = nil
        hapticEngine = nil
        main { [weak self] in
            self?.status = "Controller disconnected"
            self?.isConnected = false
        }
    }

    private func attach(_ c: GCController) {
        attached = c
        let name = c.vendorName ?? "Controller"
        main { [weak self] in
            self?.status = "Connected: \(name)"
            self?.isConnected = true
        }

        // Default light bar colour until a backend status arrives.
        c.light?.color = GCColor(red: 0.0, green: 0.4, blue: 1.0)

        // Haptic engine
        if let haptics = c.haptics?.createEngine(withLocality: .default) {
            try? haptics.start()
            hapticEngine = haptics
        }

        guard let gp = c.extendedGamepad else { return }
        wireHandlers(gp)

        log("\(name) attached")
    }

    // MARK: - Input handlers

    private func wireHandlers(_ gp: GCExtendedGamepad) {

        // Sticks (log only)
        gp.leftThumbstick.valueChangedHandler  = { [weak self] _, x, y in self?.log("L-Stick  x:\(f(x))  y:\(f(y))") }
        gp.rightThumbstick.valueChangedHandler = { [weak self] _, x, y in self?.log("R-Stick  x:\(f(x))  y:\(f(y))") }

        // Triggers (log only)
        gp.leftTrigger.valueChangedHandler  = { [weak self] _, v, _ in self?.log("L2  \(f(v))") }
        gp.rightTrigger.valueChangedHandler = { [weak self] _, v, _ in self?.log("R2  \(f(v))") }

        // Shoulders (log only)
        gp.leftShoulder.pressedChangedHandler  = { [weak self] _, _, p in self?.log("L1  \(p ? "▼" : "▲")") }
        gp.rightShoulder.pressedChangedHandler = { [weak self] _, _, p in self?.log("R1  \(p ? "▼" : "▲")") }

        // ✕ → approve
        gp.buttonA.pressedChangedHandler = { [weak self] _, _, p in
            self?.log("Cross  \(p ? "▼" : "▲")")
            if p { self?.backend?.sendApprove() }
        }

        // ○ → deny
        gp.buttonB.pressedChangedHandler = { [weak self] _, _, p in
            self?.log("Circle  \(p ? "▼" : "▲")")
            if p { self?.backend?.sendDeny() }
        }

        // □ / △ (log only — actions assigned in Milestone 4)
        gp.buttonX.pressedChangedHandler = { [weak self] _, _, p in self?.log("Square   \(p ? "▼" : "▲")") }
        gp.buttonY.pressedChangedHandler = { [weak self] _, _, p in self?.log("Triangle \(p ? "▼" : "▲")") }

        // Stick clicks (log only)
        gp.leftThumbstickButton?.pressedChangedHandler  = { [weak self] _, _, p in self?.log("L3  \(p ? "▼" : "▲")") }
        gp.rightThumbstickButton?.pressedChangedHandler = { [weak self] _, _, p in self?.log("R3  \(p ? "▼" : "▲")") }

        // D-pad → navigate cards (edge-triggered, left/right only)
        gp.dpad.valueChangedHandler = { [weak self] _, x, y in
            guard let self else { return }
            self.log("D-pad  x:\(f(x))  y:\(f(y))")
            if x > 0.5 && self.dpadLastX <= 0.5 {
                main { self.backend?.navigate(delta: +1) }
            } else if x < -0.5 && self.dpadLastX >= -0.5 {
                main { self.backend?.navigate(delta: -1) }
            }
            self.dpadLastX = x
        }

        // Options / Create (log only)
        gp.buttonMenu.pressedChangedHandler     = { [weak self] _, _, p in self?.log("Options  \(p ? "▼" : "▲")") }
        gp.buttonOptions?.pressedChangedHandler = { [weak self] _, _, p in self?.log("Create   \(p ? "▼" : "▲")") }

        // DualSense-specific: touchpad swipe → navigate; click → log
        if let ds = gp as? GCDualSenseGamepad {
            ds.touchpadButton.pressedChangedHandler = { [weak self] _, _, p in
                self?.log("Touchpad click  \(p ? "▼" : "▲")")
            }

            ds.touchpadPrimary.valueChangedHandler = { [weak self] _, x, y in
                guard let self else { return }
                self.log("Touchpad  x:\(f(x))  y:\(f(y))")
                if abs(x) < 0.1 {
                    self.touchpadNavigated = false     // finger lifted/centred
                } else if !self.touchpadNavigated {
                    if x > 0.55 {
                        main { self.backend?.navigate(delta: +1) }
                        self.touchpadNavigated = true
                    } else if x < -0.55 {
                        main { self.backend?.navigate(delta: -1) }
                        self.touchpadNavigated = true
                    }
                }
            }

            ds.touchpadSecondary.valueChangedHandler = { [weak self] _, x, y in
                self?.log("Touchpad2  x:\(f(x))  y:\(f(y))")
            }
        }
    }

    // MARK: - Outputs driven by backend state

    func setLightBar(for status: AgentStatus) {
        attached?.light?.color = status.lightBarColor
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
        guard
            let pattern = try? CHHapticPattern(events: [event], parameters: []),
            let player = try? engine.makePlayer(with: pattern)
        else { return }
        try? player.start(atTime: CHHapticTimeImmediate)
    }

    // MARK: - Logging

    private func log(_ msg: String) {
        main { [weak self] in
            guard let self else { return }
            let ts = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
            self.inputLog.append("[\(ts)]  \(msg)")
            if self.inputLog.count > 300 { self.inputLog.removeFirst(100) }
        }
    }
}

// MARK: - Light bar colour map (requires GameController import here)

extension AgentStatus {
    var lightBarColor: GCColor {
        switch self {
        case .idle:    return GCColor(red: 0.1, green: 0.1, blue: 0.1)
        case .running: return GCColor(red: 0.0, green: 0.4, blue: 1.0)
        case .blocked: return GCColor(red: 1.0, green: 0.4, blue: 0.0)
        case .done:    return GCColor(red: 0.0, green: 0.8, blue: 0.2)
        case .error:   return GCColor(red: 1.0, green: 0.0, blue: 0.0)
        }
    }
}

// MARK: - Helpers

private func main(_ block: @escaping () -> Void) {
    if Thread.isMainThread { block() } else { DispatchQueue.main.async(execute: block) }
}

private func f(_ v: Float) -> String { String(format: "% .2f", v) }
