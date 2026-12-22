import Foundation
#if canImport(GameController)
import GameController
#endif

/// Connects external MFi / DualSense / Xbox controllers directly to the same
/// discrete cockpit actions exposed on VoiceOver cards.
@MainActor
public final class GameControllerManager {
    private weak var engine: GameEngine?
    public private(set) var isControllerConnected: Bool = false
    public private(set) var controllerName: String = "لا يوجد ذراع تحكم"

    public init(engine: GameEngine) {
        self.engine = engine
        observeControllers()
    }

    private func observeControllers() {
        #if canImport(GameController)
        NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let controller = notification.object as? GCController else { return }
            Task { @MainActor in
                self?.configure(controller)
            }
        }

        NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isControllerConnected = false
                self?.controllerName = "لا يوجد ذراع تحكم"
            }
        }

        if let existing = GCController.controllers().first {
            configure(existing)
        }
        #endif
    }

    #if canImport(GameController)
    private func configure(_ controller: GCController) {
        isControllerConnected = true
        controllerName = controller.vendorName ?? "ذراع تحكم خارجي"

        guard let pad = controller.extendedGamepad else { return }

        // Face buttons
        pad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.fireSelectedWeapon() }
        }
        pad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.deployFlares() }
        }
        pad.buttonX.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.lockNearestHostileOrObjective() }
        }
        pad.buttonY.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.switchMode() }
        }

        // Shoulders & triggers
        pad.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.cycleWeapon() }
        }
        pad.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.performAcousticScan(narrowBeam: true) }
        }
        pad.leftTrigger.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.toggleAirBrake() }
        }
        pad.rightTrigger.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.toggleAfterburner() }
        }

        // D-Pad for crisp accessible steering
        pad.dpad.left.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.adjustHeading(by: -15) }
        }
        pad.dpad.right.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.adjustHeading(by: 15) }
        }
        pad.dpad.up.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.adjustAltitude(by: 250) }
        }
        pad.dpad.down.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor in self?.engine?.adjustAltitude(by: -250) }
        }
    }
    #endif
}
