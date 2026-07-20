import Foundation
import GameController

class ControllerManager: ObservableObject {
    @Published var status = "No controller detected"
    @Published var isConnected = false
    @Published var inputLog: [String] = []

    private var attached: GCController?

    init() {
        NotificationCenter.default.addObserver(
            self, selector: #selector(didConnect(_:)),
            name: .GCControllerDidConnect, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(didDisconnect(_:)),
            name: .GCControllerDidDisconnect, object: nil)

        for c in GCController.controllers() where c.extendedGamepad != nil {
            attach(c)
            break
        }
    }

    @objc private func didConnect(_ n: Notification) {
        guard let c = n.object as? GCController, c.extendedGamepad != nil, attached == nil else { return }
        attach(c)
    }

    @objc private func didDisconnect(_ n: Notification) {
        guard (n.object as? GCController) === attached else { return }
        attached = nil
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

        // Prove output works: set light bar to cyan
        c.light?.color = GCColor(red: 0.0, green: 0.8, blue: 0.8)

        guard let gp = c.extendedGamepad else { return }

        gp.leftThumbstick.valueChangedHandler  = { [weak self] _, x, y in self?.log("L-Stick   x:\(f(x))  y:\(f(y))") }
        gp.rightThumbstick.valueChangedHandler = { [weak self] _, x, y in self?.log("R-Stick   x:\(f(x))  y:\(f(y))") }

        gp.leftTrigger.valueChangedHandler  = { [weak self] _, v, _ in self?.log("L2  \(f(v))") }
        gp.rightTrigger.valueChangedHandler = { [weak self] _, v, _ in self?.log("R2  \(f(v))") }

        gp.leftShoulder.pressedChangedHandler  = { [weak self] _, _, p in self?.log("L1  \(p ? "▼" : "▲")") }
        gp.rightShoulder.pressedChangedHandler = { [weak self] _, _, p in self?.log("R1  \(p ? "▼" : "▲")") }

        gp.buttonA.pressedChangedHandler = { [weak self] _, _, p in self?.log("Cross    \(p ? "▼" : "▲")") }
        gp.buttonB.pressedChangedHandler = { [weak self] _, _, p in self?.log("Circle   \(p ? "▼" : "▲")") }
        gp.buttonX.pressedChangedHandler = { [weak self] _, _, p in self?.log("Square   \(p ? "▼" : "▲")") }
        gp.buttonY.pressedChangedHandler = { [weak self] _, _, p in self?.log("Triangle \(p ? "▼" : "▲")") }

        gp.leftThumbstickButton?.pressedChangedHandler  = { [weak self] _, _, p in self?.log("L3  \(p ? "▼" : "▲")") }
        gp.rightThumbstickButton?.pressedChangedHandler = { [weak self] _, _, p in self?.log("R3  \(p ? "▼" : "▲")") }

        gp.dpad.valueChangedHandler = { [weak self] _, x, y in self?.log("D-pad  x:\(f(x))  y:\(f(y))") }

        gp.buttonMenu.pressedChangedHandler    = { [weak self] _, _, p in self?.log("Options  \(p ? "▼" : "▲")") }
        gp.buttonOptions?.pressedChangedHandler = { [weak self] _, _, p in self?.log("Create   \(p ? "▼" : "▲")") }

        // DualSense-specific: touchpad
        if let ds = gp as? GCDualSenseGamepad {
            ds.touchpadButton.pressedChangedHandler = { [weak self] _, _, p in
                self?.log("Touchpad click  \(p ? "▼" : "▲")")
            }
            ds.touchpadPrimary.valueChangedHandler = { [weak self] _, x, y in
                self?.log("Touchpad1  x:\(f(x))  y:\(f(y))")
            }
            ds.touchpadSecondary.valueChangedHandler = { [weak self] _, x, y in
                self?.log("Touchpad2  x:\(f(x))  y:\(f(y))")
            }
        }

        log("\(name) attached — light bar set to cyan ✓")
    }

    private func log(_ msg: String) {
        main { [weak self] in
            guard let self else { return }
            let ts = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
            self.inputLog.append("[\(ts)]  \(msg)")
            if self.inputLog.count > 300 { self.inputLog.removeFirst(100) }
        }
    }
}

private func main(_ block: @escaping () -> Void) {
    if Thread.isMainThread { block() } else { DispatchQueue.main.async(execute: block) }
}

private func f(_ v: Float) -> String { String(format: "% .2f", v) }
