import Foundation
#if canImport(CoreHaptics)
import CoreHaptics
#endif

public enum HapticPatternKind: Sendable {
    case cardFocus
    case maneuverConfirm
    case missileLaunch
    case flareBurst
    case radarLockWarning
    case stallBuffet
    case hullImpact
    case reconPing
    case dataLinkDrop
}

@MainActor
public final class HapticsManager {
    #if canImport(CoreHaptics)
    private var engine: CHHapticEngine?
    #endif
    private var isEnabled: Bool = true
    private var lastStallPulse: Date = .distantPast

    public init() {
        prepareEngine()
    }

    public func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
    }

    public func prepareEngine() {
        #if canImport(CoreHaptics)
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            engine.isAutoShutdownEnabled = true
            engine.resetHandler = { [weak self] in
                Task { @MainActor in
                    try? self?.engine?.start()
                }
            }
            engine.stoppedHandler = { _ in }
            try engine.start()
            self.engine = engine
        } catch {
            self.engine = nil
        }
        #endif
    }

    public func play(_ kind: HapticPatternKind) {
        guard isEnabled else { return }
        if kind == .stallBuffet {
            let now = Date.now
            guard now.timeIntervalSince(lastStallPulse) > 0.35 else { return }
            lastStallPulse = now
        }

        #if canImport(CoreHaptics)
        guard let engine else { return }
        do {
            let events = buildEvents(for: kind)
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try engine.start()
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            // Silently ignore if audio/haptics session is interrupted
        }
        #endif
    }

    #if canImport(CoreHaptics)
    private func buildEvents(for kind: HapticPatternKind) -> [CHHapticEvent] {
        switch kind {
        case .cardFocus:
            return [transient(intensity: 0.3, sharpness: 0.7, time: 0)]
        case .maneuverConfirm:
            return [
                transient(intensity: 0.55, sharpness: 0.5, time: 0),
                transient(intensity: 0.75, sharpness: 0.8, time: 0.08)
            ]
        case .missileLaunch:
            return [
                continuous(intensity: 0.95, sharpness: 0.35, duration: 0.25, time: 0),
                transient(intensity: 1.0, sharpness: 0.9, time: 0.22)
            ]
        case .flareBurst:
            return [0.0, 0.07, 0.14].map { transient(intensity: 0.65, sharpness: 0.95, time: $0) }
        case .radarLockWarning:
            return [
                transient(intensity: 0.85, sharpness: 1.0, time: 0),
                transient(intensity: 0.85, sharpness: 1.0, time: 0.12)
            ]
        case .stallBuffet:
            return [continuous(intensity: 0.7, sharpness: 0.2, duration: 0.24, time: 0)]
        case .hullImpact:
            return [
                transient(intensity: 1.0, sharpness: 0.2, time: 0),
                continuous(intensity: 0.85, sharpness: 0.15, duration: 0.45, time: 0.04)
            ]
        case .reconPing:
            return [transient(intensity: 0.4, sharpness: 0.95, time: 0)]
        case .dataLinkDrop:
            return [
                continuous(intensity: 0.5, sharpness: 0.15, duration: 0.18, time: 0),
                transient(intensity: 0.7, sharpness: 0.4, time: 0.24)
            ]
        }
    }

    private func transient(intensity: Float, sharpness: Float, time: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: time
        )
    }

    private func continuous(intensity: Float, sharpness: Float, duration: TimeInterval, time: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: time,
            duration: duration
        )
    }
    #endif
}
